defmodule Auth.Events.Publisher do
  @moduledoc """
  Publishes auth events to RabbitMQ.

  Delivery is best effort: an event raised while the broker is unreachable is logged
  and dropped, so that RabbitMQ being down never blocks a registration.

  The state is the open `AMQP.Channel`, or `nil` while disconnected.
  """

  use GenServer
  require Logger

  @reconnect_interval 5_000

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "Publishes `user.signup`, which makes the alert service send the welcome e-mail."
  def publish_user_signup(user) do
    event = %{
      event: "user.signup",
      data: %{
        id: user.id,
        email: user.email,
        name: user.name,
        created_at: user.inserted_at
      },
      timestamp: Shared.DateTime.now_iso8601()
    }

    GenServer.cast(__MODULE__, {:publish, "user.signup", event})
  end

  @impl true
  def init(nil) do
    Process.flag(:trap_exit, true)
    {:ok, nil, {:continue, :connect}}
  end

  @impl true
  def handle_continue(:connect, nil), do: {:noreply, connect()}

  @impl true
  def handle_info(:connect, nil), do: {:noreply, connect()}

  # A channel dies with its connection, so watching the channel covers both
  def handle_info({:DOWN, _ref, :process, pid, reason}, %AMQP.Channel{pid: pid} = channel) do
    Logger.error("Lost the RabbitMQ channel: #{inspect(reason)}")
    close(channel.conn)
    {:noreply, retry_later()}
  end

  def handle_info(_message, channel), do: {:noreply, channel}

  @impl true
  def handle_cast({:publish, routing_key, _event}, nil) do
    Logger.warning("Dropped event #{routing_key}: not connected to RabbitMQ")
    {:noreply, nil}
  end

  def handle_cast({:publish, routing_key, event}, channel) do
    options = [persistent: true, content_type: "application/json"]

    case AMQP.Basic.publish(channel, exchange(), routing_key, Jason.encode!(event), options) do
      :ok -> Logger.info("Published event #{routing_key}")
      {:error, reason} -> Logger.error("Failed to publish #{routing_key}: #{inspect(reason)}")
    end

    {:noreply, channel}
  end

  @impl true
  def terminate(_reason, nil), do: :ok
  def terminate(_reason, channel), do: close(channel.conn)

  defp connect do
    with {:ok, connection} <- AMQP.Connection.open(Application.fetch_env!(:auth, :rabbitmq)),
         {:ok, channel} <- open_channel(connection) do
      Process.monitor(channel.pid)
      Logger.info("Publisher connected to RabbitMQ")
      channel
    else
      {:error, reason} ->
        Logger.error("Publisher failed to connect to RabbitMQ: #{inspect(reason)}")
        retry_later()
    end
  end

  defp open_channel(connection) do
    with {:ok, channel} <- AMQP.Channel.open(connection),
         :ok <- AMQP.Exchange.declare(channel, exchange(), :topic, durable: true) do
      {:ok, channel}
    else
      {:error, reason} ->
        close(connection)
        {:error, reason}
    end
  end

  defp retry_later do
    Process.send_after(self(), :connect, @reconnect_interval)
    nil
  end

  defp close(connection) do
    if Process.alive?(connection.pid), do: AMQP.Connection.close(connection)
    :ok
  end

  defp exchange, do: Application.fetch_env!(:auth, :rabbitmq_exchange)
end

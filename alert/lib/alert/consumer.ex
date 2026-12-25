defmodule Alert.Consumer do
  @moduledoc """
  RabbitMQ consumer for user signup events.

  A delivery that fails to send is rejected with `requeue: true`. The quorum queue
  delays the redelivery and dead-letters the message after `x-delivery-limit`.
  """

  use GenServer
  require Logger

  @routing_key "user.signup"
  @prefetch_count 10

  @disconnected %{
    connection: nil,
    connection_ref: nil,
    channel: nil,
    channel_ref: nil,
    consumer_tag: nil
  }

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # So that terminate/2 runs on shutdown and closes the connection.
    Process.flag(:trap_exit, true)
    send(self(), :connect)
    {:ok, @disconnected}
  end

  @impl true
  def handle_info(:connect, state) do
    case connect() do
      {:ok, connected} ->
        Logger.info("Connected to RabbitMQ")
        {:noreply, connected}

      {:error, reason} ->
        Logger.error("Failed to connect to RabbitMQ: #{inspect(reason)}")
        schedule_reconnect()
        {:noreply, state}
    end
  end

  def handle_info(
        {:basic_deliver, payload, %{consumer_tag: tag} = meta},
        %{consumer_tag: tag} = state
      ) do
    settle(state.channel, meta.delivery_tag, process(payload))
    {:noreply, state}
  end

  # A delivery from an old channel: the broker has already requeued it.
  def handle_info({:basic_deliver, _payload, _meta}, state), do: {:noreply, state}

  def handle_info({:basic_consume_ok, _meta}, state) do
    Logger.info("Consumer registered")
    {:noreply, state}
  end

  def handle_info({:basic_cancel, %{consumer_tag: tag}}, %{consumer_tag: tag} = state) do
    Logger.warning("Consumer cancelled")
    {:noreply, reconnect(state)}
  end

  def handle_info({:basic_cancel, _meta}, state), do: {:noreply, state}

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{connection_ref: ref} = state) do
    Logger.error("RabbitMQ connection lost: #{inspect(reason)}")
    {:noreply, reconnect(state)}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{channel_ref: ref} = state) do
    Logger.error("RabbitMQ channel lost: #{inspect(reason)}")
    {:noreply, reconnect(state)}
  end

  # A :DOWN that belongs to an old connection or channel.
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state), do: {:noreply, state}

  @impl true
  def terminate(_reason, %{connection: nil}), do: :ok
  def terminate(_reason, state), do: close(state.connection)

  defp reconnect(state) do
    Process.demonitor(state.connection_ref, [:flush])
    Process.demonitor(state.channel_ref, [:flush])
    close(state.connection)
    schedule_reconnect()
    @disconnected
  end

  defp schedule_reconnect do
    Process.send_after(self(), :connect, config(:rabbitmq_reconnect_interval_ms))
  end

  defp connect do
    options = [
      host: config(:rabbitmq_host),
      username: config(:rabbitmq_user),
      password: config(:rabbitmq_pass)
    ]

    with {:ok, connection} <- AMQP.Connection.open(options) do
      case setup(connection) do
        {:ok, channel, consumer_tag} ->
          {:ok,
           %{
             connection: connection,
             connection_ref: Process.monitor(connection.pid),
             channel: channel,
             channel_ref: Process.monitor(channel.pid),
             consumer_tag: consumer_tag
           }}

        {:error, reason} ->
          close(connection)
          {:error, reason}
      end
    end
  end

  # The broker closes the channel on a refused declaration, which can surface as an exit.
  defp setup(connection) do
    exchange = config(:rabbitmq_exchange)
    queue = config(:rabbitmq_queue)

    with {:ok, channel} <- AMQP.Channel.open(connection),
         :ok <- AMQP.Exchange.declare(channel, exchange, :topic, durable: true),
         :ok <- declare_dead_letter(channel, exchange <> ".dead", queue),
         {:ok, _} <-
           AMQP.Queue.declare(channel, queue,
             durable: true,
             arguments: queue_arguments(exchange, queue)
           ),
         :ok <- AMQP.Queue.bind(channel, queue, exchange, routing_key: @routing_key),
         :ok <- AMQP.Basic.qos(channel, prefetch_count: @prefetch_count),
         {:ok, consumer_tag} <- AMQP.Basic.consume(channel, queue) do
      {:ok, channel, consumer_tag}
    end
  catch
    :exit, reason -> {:error, reason}
  end

  defp declare_dead_letter(channel, dead_exchange, queue) do
    dead_queue = queue <> ".dead"
    arguments = [{"x-queue-type", :longstr, "quorum"}]

    with :ok <- AMQP.Exchange.declare(channel, dead_exchange, :direct, durable: true),
         {:ok, _} <- AMQP.Queue.declare(channel, dead_queue, durable: true, arguments: arguments) do
      AMQP.Queue.bind(channel, dead_queue, dead_exchange, routing_key: queue)
    end
  end

  defp queue_arguments(exchange, queue) do
    [
      {"x-queue-type", :longstr, "quorum"},
      {"x-delivery-limit", :long, config(:rabbitmq_max_retries)},
      {"x-delayed-retry-type", :longstr, "failed"},
      {"x-delayed-retry-min", :long, config(:rabbitmq_retry_min_ms)},
      {"x-delayed-retry-max", :long, config(:rabbitmq_retry_max_ms)},
      {"x-dead-letter-exchange", :longstr, exchange <> ".dead"},
      {"x-dead-letter-routing-key", :longstr, queue}
    ]
  end

  defp close(connection) do
    AMQP.Connection.close(connection)
  catch
    :exit, _reason -> :ok
  end

  # If the channel died meanwhile, the :DOWN message triggers the reconnect.
  defp settle(channel, delivery_tag, outcome) do
    case outcome do
      :ack -> AMQP.Basic.ack(channel, delivery_tag)
      # Must be reject, not nack: only reject counts towards x-delivery-limit.
      :retry -> AMQP.Basic.reject(channel, delivery_tag, requeue: true)
      :dead_letter -> AMQP.Basic.reject(channel, delivery_tag, requeue: false)
    end
  catch
    :exit, _reason -> :ok
  end

  # Payloads, addresses and names must never reach the log.
  defp process(payload) do
    case Jason.decode(payload) do
      {:ok, event} ->
        handle_event(event)

      {:error, _reason} ->
        Logger.error("Dead-lettering a message that is not JSON")
        :dead_letter
    end
  end

  defp handle_event(%{"event" => "user.signup", "data" => %{"email" => email} = data})
       when is_binary(email) do
    context = "user.signup event, user id #{inspect(data["id"])}"
    Logger.info("Processing #{context}")

    try do
      case Alert.Mailer.send_welcome_email(data) do
        :ok ->
          Logger.info("Welcome email sent for #{context}")
          :ack

        {:error, reason} ->
          Logger.error("Failed to process #{context}: #{inspect(error_tag(reason))}")
          :retry
      end
    catch
      kind, reason ->
        Logger.error("Failed to process #{context}: #{kind} #{inspect(error_tag(reason))}")
        :retry
    end
  end

  defp handle_event(%{"event" => "user.signup"}) do
    Logger.error("Dead-lettering a user.signup event without an e-mail")
    :dead_letter
  end

  defp handle_event(event) do
    Logger.warning("Unknown event type: #{inspect(event_type(event))}")
    :ack
  end

  defp event_type(%{"event" => type}) when is_binary(type), do: type
  defp event_type(_event), do: nil

  # Error details (e.g. SMTP replies) can quote the address, so keep only the tag.
  defp error_tag(%module{}), do: module
  defp error_tag(reason) when is_atom(reason), do: reason

  defp error_tag(reason) when is_tuple(reason) and tuple_size(reason) > 0,
    do: error_tag(elem(reason, 0))

  defp error_tag(_reason), do: :unknown

  defp config(key), do: Application.fetch_env!(:alert, key)
end

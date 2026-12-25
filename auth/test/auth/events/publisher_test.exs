defmodule Auth.Events.PublisherTest do
  @moduledoc "Runs against a real RabbitMQ."

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias Auth.Accounts.User
  alias Auth.Events.Publisher

  @user %User{
    id: 42,
    email: "ann@example.com",
    name: "Ann",
    inserted_at: ~U[2026-01-02 03:04:05Z]
  }

  # Subscribes the test process to the exchange
  setup do
    {:ok, connection} = AMQP.Connection.open(Application.fetch_env!(:auth, :rabbitmq))
    on_exit(fn -> AMQP.Connection.close(connection) end)

    exchange = Application.fetch_env!(:auth, :rabbitmq_exchange)
    {:ok, channel} = AMQP.Channel.open(connection)
    :ok = AMQP.Exchange.declare(channel, exchange, :topic, durable: true)
    {:ok, %{queue: queue}} = AMQP.Queue.declare(channel, "", exclusive: true)
    :ok = AMQP.Queue.bind(channel, queue, exchange, routing_key: "user.signup")
    {:ok, _tag} = AMQP.Basic.consume(channel, queue, nil, no_ack: true)
    assert_receive {:basic_consume_ok, _}, 1_000

    if publisher_channel() == nil, do: reconnect()
    :ok
  end

  defp publisher_channel, do: :sys.get_state(Publisher)

  # Does not wait for the publisher's own timer
  defp reconnect do
    send(Publisher, :connect)
    assert %AMQP.Channel{} = publisher_channel()
  end

  test "publishes the signup event the alert service reads" do
    Publisher.publish_user_signup(@user)

    assert_receive {:basic_deliver, payload, meta}, 1_000
    assert %{content_type: "application/json", persistent: true} = meta

    assert %{
             "event" => "user.signup",
             "data" => %{
               "id" => 42,
               "email" => "ann@example.com",
               "name" => "Ann",
               "created_at" => "2026-01-02T03:04:05Z"
             },
             "timestamp" => timestamp
           } = Jason.decode!(payload)

    assert {:ok, _, 0} = DateTime.from_iso8601(timestamp)
  end

  for resource <- [:connection, :channel] do
    test "drops events after losing its #{resource}, until it has reconnected" do
      %AMQP.Channel{conn: connection} = channel = publisher_channel()
      lost = %{connection: connection.pid, channel: channel.pid}[unquote(resource)]

      log =
        capture_log(fn ->
          refs = Enum.map([channel.pid, connection.pid], &Process.monitor/1)
          Process.exit(lost, :kill)
          # Losing only the channel must not leave the connection open
          for ref <- refs, do: assert_receive({:DOWN, ^ref, :process, _, _}, 1_000)

          Publisher.publish_user_signup(@user)
          assert publisher_channel() == nil
        end)

      assert log =~ "Dropped event user.signup"
      refute log =~ @user.email

      reconnect()
      Publisher.publish_user_signup(%{@user | id: 43})
      assert_receive {:basic_deliver, payload, _meta}, 1_000
      assert %{"data" => %{"id" => 43}} = Jason.decode!(payload)
      refute_received {:basic_deliver, _, _}
    end
  end
end

defmodule Alert.ConsumerTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog
  import Swoosh.TestAssertions
  import Alert.Test.Broker

  alias Alert.Consumer
  alias Swoosh.Adapters.Test, as: TestAdapter

  @moduletag capture_log: true

  @attempts 1 + Application.compile_env!(:alert, :rabbitmq_max_retries)

  # The consumer process sends the mail, so Swoosh has to report to the test process.
  setup :set_swoosh_global

  setup do
    {connection, channel} = open()
    delete_topology(channel)

    on_exit(fn ->
      {cleanup, cleanup_channel} = open()
      delete_topology(cleanup_channel)
      AMQP.Connection.close(cleanup)
      AMQP.Connection.close(connection)
    end)

    count_attempts()
    %{channel: channel}
  end

  defp count_attempts do
    handler = {__MODULE__, self()}
    events = [[:swoosh, :deliver, :stop], [:swoosh, :deliver, :exception]]
    :ok = :telemetry.attach_many(handler, events, &__MODULE__.forward_attempt/4, self())
    on_exit(fn -> :telemetry.detach(handler) end)
  end

  def forward_attempt(_event, _measurements, _metadata, test_pid), do: send(test_pid, :attempt)

  defp start_consumer do
    start_supervised!(Consumer)
    wait_until_consuming()
  end

  defp wait_until_consuming do
    wait_until(fn ->
      state = :sys.get_state(Consumer)
      state.consumer_tag && state
    end)
  end

  defp signup(data \\ %{}) do
    data = Map.merge(%{"id" => 1, "email" => "ann@example.com", "name" => "Ann"}, data)
    Jason.encode!(%{"event" => "user.signup", "data" => data})
  end

  defp attempts do
    receive do
      :attempt -> 1 + attempts()
    after
      # Longer than the maximum retry delay.
      300 -> 0
    end
  end

  # Stopping the consumer requeues anything it left unacknowledged.
  defp assert_queue_drained(channel) do
    :sys.get_state(Consumer)
    :ok = stop_supervised!(Consumer)
    deadline = System.monotonic_time(:millisecond) + 300

    wait_until(fn ->
      assert get(channel, queue()) == nil
      System.monotonic_time(:millisecond) > deadline
    end)
  end

  defp dead_letter(channel), do: wait_until(fn -> get(channel, dead_queue()) end)

  test "sends one mail for a valid event and leaves the queue empty", %{channel: channel} do
    start_consumer()
    publish(channel, signup())

    assert_receive {:email, %{to: [{"Ann", "ann@example.com"}]}}, 2_000
    assert attempts() == 1
    assert_queue_drained(channel)
    assert get(channel, dead_queue()) == nil
  end

  test "retries a failing mail up to the limit, then dead-letters it", %{channel: channel} do
    TestAdapter.fail_next_delivery({:rejected, "ann@example.com"}, 100)
    start_consumer()
    body = signup()

    log =
      capture_log(fn ->
        publish(channel, body)
        assert dead_letter(channel) == body
      end)

    assert attempts() == @attempts
    assert_no_email_sent()
    assert_queue_drained(channel)
    refute log =~ "ann@example.com"
  end

  test "retries when the mailer raises", %{channel: channel} do
    previous = Application.fetch_env!(:alert, Alert.Mailer)
    on_exit(fn -> Application.put_env(:alert, Alert.Mailer, previous) end)

    Application.put_env(
      :alert,
      Alert.Mailer,
      Keyword.put(previous, :adapter, Alert.Test.RaisingAdapter)
    )

    start_consumer()
    body = signup()

    log =
      capture_log(fn ->
        publish(channel, body)
        assert dead_letter(channel) == body
      end)

    assert attempts() == @attempts
    refute log =~ "ann@example.com"
  end

  test "sends the mail when a retry succeeds", %{channel: channel} do
    TestAdapter.fail_next_delivery(:temporary)
    start_consumer()
    publish(channel, signup())

    assert_receive {:email, _}, 2_000
    assert attempts() == 2
    assert_queue_drained(channel)
    assert get(channel, dead_queue()) == nil
  end

  test "dead-letters undeliverable bodies without a mail attempt", %{channel: channel} do
    start_consumer()

    bodies = [
      "not json {",
      Jason.encode!(%{"event" => "user.signup", "data" => %{"id" => 1}}),
      Jason.encode!(%{"event" => "user.signup", "data" => %{"email" => 42}}),
      Jason.encode!(%{"event" => "user.signup"})
    ]

    for body <- bodies do
      publish(channel, body)
      assert dead_letter(channel) == body
    end

    assert attempts() == 0
  end

  test "acknowledges an unknown event type", %{channel: channel} do
    start_consumer()
    publish(channel, Jason.encode!(%{"event" => "user.deleted", "data" => %{}}))
    # Queues are FIFO: once this mail is out, the unknown event has been handled.
    publish(channel, signup())

    assert_receive {:email, _}, 2_000
    assert_queue_drained(channel)
    assert get(channel, dead_queue()) == nil
  end

  for resource <- [:connection, :channel] do
    test "reconnects after its #{resource} is killed", %{channel: channel} do
      old = start_consumer()
      Process.exit(old[unquote(resource)].pid, :kill)

      wait_until(fn -> wait_until_consuming().consumer_tag != old.consumer_tag end)
      publish(channel, signup())

      assert_receive {:email, _}, 2_000
      refute Process.alive?(old.connection.pid)
    end
  end

  test "reconnects after the broker cancels the consumer", %{channel: channel} do
    old = start_consumer()
    {:ok, _} = AMQP.Queue.delete(channel, queue())

    wait_until(fn -> wait_until_consuming().consumer_tag != old.consumer_tag end)
    publish(channel, signup())

    assert_receive {:email, _}, 2_000
  end

  test "keeps retrying while a declaration is refused", %{channel: channel} do
    # A classic queue of the same name makes the quorum declaration fail.
    {:ok, _} = AMQP.Queue.declare(channel, queue(), durable: true)

    :erlang.trace_pattern({AMQP.Connection, :close, 1}, true, [])
    pid = start_supervised!({Consumer, []})
    :erlang.trace(pid, true, [:call])

    # Two closed connections: the failure was survived and retried without a leak.
    for _ <- 1..2 do
      assert_receive {:trace, ^pid, :call, {AMQP.Connection, :close, [connection]}}, 2_000
      wait_until(fn -> not Process.alive?(connection.pid) end)
    end

    assert Process.whereis(Consumer) == pid

    {:ok, _} = AMQP.Queue.delete(channel, queue())
    wait_until_consuming()
  end
end

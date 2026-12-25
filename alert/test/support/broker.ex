defmodule Alert.Test.Broker do
  @moduledoc "Helpers for tests that run against a real RabbitMQ."

  def exchange, do: Application.fetch_env!(:alert, :rabbitmq_exchange)
  def queue, do: Application.fetch_env!(:alert, :rabbitmq_queue)
  def dead_queue, do: queue() <> ".dead"

  def open do
    {:ok, connection} =
      AMQP.Connection.open(
        host: Application.fetch_env!(:alert, :rabbitmq_host),
        username: Application.fetch_env!(:alert, :rabbitmq_user),
        password: Application.fetch_env!(:alert, :rabbitmq_pass)
      )

    {:ok, channel} = AMQP.Channel.open(connection)
    {connection, channel}
  end

  def delete_topology(channel) do
    {:ok, _} = AMQP.Queue.delete(channel, queue())
    {:ok, _} = AMQP.Queue.delete(channel, dead_queue())
    :ok = AMQP.Exchange.delete(channel, exchange())
    :ok = AMQP.Exchange.delete(channel, exchange() <> ".dead")
  end

  def publish(channel, payload) do
    :ok = AMQP.Basic.publish(channel, exchange(), "user.signup", payload, persistent: true)
  end

  def get(channel, queue) do
    case AMQP.Basic.get(channel, queue, no_ack: true) do
      {:ok, payload, _meta} -> payload
      {:empty, _meta} -> nil
    end
  end

  @doc "Polls until `fun` returns a truthy value and returns it."
  def wait_until(fun, timeout_ms \\ 5_000) do
    poll(fun, System.monotonic_time(:millisecond) + timeout_ms)
  end

  defp poll(fun, deadline) do
    cond do
      result = fun.() ->
        result

      System.monotonic_time(:millisecond) > deadline ->
        raise "condition not met in time"

      true ->
        Process.sleep(10)
        poll(fun, deadline)
    end
  end
end

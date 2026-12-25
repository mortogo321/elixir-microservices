defmodule Alert.MailerTest do
  use ExUnit.Case, async: false

  import Swoosh.TestAssertions

  alias Alert.Mailer
  alias Swoosh.Adapters.Test, as: TestAdapter

  defp send_mail(data) do
    assert :ok = Mailer.send_welcome_email(data)
    assert_received {:email, email}
    email
  end

  test "sets subject and recipient" do
    email = send_mail(%{"email" => "ann@example.com", "name" => "Ann"})

    assert email.subject == "Welcome to Elixir Demo!"
    assert email.to == [{"Ann", "ann@example.com"}]
    assert_no_email_sent()
  end

  test "falls back to User when the name is nil, empty or missing" do
    for data <- [%{"name" => nil}, %{"name" => ""}, %{}] do
      email = send_mail(Map.put(data, "email", "ann@example.com"))

      assert email.to == [{"User", "ann@example.com"}]
      assert email.text_body =~ "Welcome, User!"
      assert email.html_body =~ "Welcome, User!"
    end
  end

  test "escapes the name in HTML only" do
    name = ~s(<b>x</b> & "y" 'z')
    email = send_mail(%{"email" => "ann@example.com", "name" => name})

    assert email.html_body =~ "Welcome, &lt;b&gt;x&lt;/b&gt; &amp; &quot;y&quot; &#39;z&#39;!"
    refute email.html_body =~ "<b>x</b>"
    assert email.text_body =~ "Welcome, #{name}!"
  end

  test "links to the configured app_url" do
    previous = Application.fetch_env!(:alert, :app_url)
    on_exit(fn -> Application.put_env(:alert, :app_url, previous) end)
    Application.put_env(:alert, :app_url, "https://app.example.test")

    email = send_mail(%{"email" => "ann@example.com", "name" => "Ann"})

    assert email.html_body =~ ~s(href="https://app.example.test/auth/profile")
    assert email.text_body =~ "https://app.example.test/auth/profile"
  end

  test "returns the adapter error" do
    TestAdapter.fail_next_delivery(:boom)

    assert {:error, :boom} = Mailer.send_welcome_email(%{"email" => "ann@example.com"})
  end
end

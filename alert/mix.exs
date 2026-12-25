defmodule Alert.MixProject do
  use Mix.Project

  def project do
    [
      app: :alert,
      version: "0.1.0",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      releases: [
        alert: [
          include_executables_for: [:unix]
        ]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {Alert.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_env), do: ["lib"]

  defp deps do
    [
      {:shared, path: "../shared"},
      {:amqp, "~> 4.3"},
      {:jason, "~> 1.4"},
      {:swoosh, "~> 1.32"},
      {:gen_smtp, "~> 1.3"},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false}
    ]
  end
end

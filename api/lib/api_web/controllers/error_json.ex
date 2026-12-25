defmodule ApiWeb.ErrorJSON do
  @moduledoc "Renders error bodies, for the controllers and the channels."

  # Phoenix calls this with "404.json" and the like
  def render(template, _assigns) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end

  def changeset(changeset) do
    %{errors: Ecto.Changeset.traverse_errors(changeset, &interpolate/1)}
  end

  defp interpolate({message, opts}) do
    Enum.reduce(opts, message, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", fn _ -> to_string(value) end)
    end)
  end
end

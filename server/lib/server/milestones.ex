defmodule Server.Milestones do
  @moduledoc """
  One plain log line for each moment worth knowing about while people play: a new player, joining a world,
  making their look, meeting their companion, finding a secret, leaving a world. Grep the server's log for
  `milestone=` to follow a playtest.

  Every line is keyed by the player's id (the internal `user_id`, a random UUID) and nothing else about them:
  no name, no device, no address. `Server.Admin.find/1` turns an id back into a name when you need one.

      milestone=joined player=5b0c… world=The Vale
  """
  require Logger

  @doc "Log `event` for `user_id`, with a few extra `key: value` fields (each kept short and on one line)."
  @spec log(String.t() | atom(), Ecto.UUID.t(), keyword()) :: :ok
  def log(event, user_id, fields \\ []) do
    Logger.info(line(event, user_id, fields))
  end

  @doc "The line `log/3` writes. Pure."
  @spec line(String.t() | atom(), Ecto.UUID.t(), keyword()) :: String.t()
  def line(event, user_id, fields \\ []) do
    extra = Enum.map_join(fields, "", fn {k, v} -> " #{k}=#{clean(v)}" end)
    "milestone=#{event} player=#{user_id}" <> extra
  end

  @doc "How a world channel ended, in a word: `left` (travel or Leave), `dropped` (the connection went), `crashed`."
  @spec ended(term()) :: String.t()
  def ended({:shutdown, :left}), do: "left"
  def ended({:shutdown, :closed}), do: "dropped"
  def ended(:normal), do: "left"
  def ended(:shutdown), do: "left"
  def ended({:shutdown, _}), do: "left"
  def ended(_), do: "crashed"

  defp clean(v) do
    v |> to_string() |> String.replace(~r/[\r\n]+/, " ") |> String.slice(0, 80)
  end
end

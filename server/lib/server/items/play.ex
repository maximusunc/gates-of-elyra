defmodule Server.Items.Play do
  @moduledoc """
  THE INSTRUMENTS (tin whistle, hand drum, small harp): `i:play:note` with the instrument's key, which of its notes and
  when it was played (the server's clock, as the client keeps it) is passed to everyone else in the world, who sound it a
  moment after that time, so a phrase keeps its rhythm. It gives nothing; it only checks you carry the instrument (once a
  visit), that the note is one of its own, and that nobody floods the world.
  """
  use Server.ItemHook, use: "play"
  alias Server.Catalog

  # The quickest run of notes passed on.
  @gap_ms 80
  # How far a note's time may stray from ours before we put ours in.
  @drift_ms 3_000

  @impl true
  def handle("note", %{"key" => key, "n" => n, "t" => t}, ctx) when is_binary(key) and is_integer(n) and is_integer(t) do
    with %{"use" => "play", "attrs" => %{"notes" => notes, "voice" => voice}} <- Catalog.get(key),
         true <- n >= 0 and n < length(notes),
         true <- allowed?(ctx.core, "play"),
         true <- paced(ctx, :last, @gap_ms),
         true <- owns?(ctx, key) do
      now = System.system_time(:millisecond)
      t = if abs(t - now) > @drift_ms, do: now, else: t
      state = ctx.state |> Map.put(:last, ctx.now) |> Map.put({:owns, key}, true)
      [{:state, state}, {:broadcast_from, "note", %{by: ctx.user_id, key: key, n: n, voice: voice, midi: Enum.at(notes, n), t: t}}]
    else
      _ -> []
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp owns?(ctx, key), do: Map.get(ctx.state, {:owns, key}) || holds?(ctx.user_id, key)
end

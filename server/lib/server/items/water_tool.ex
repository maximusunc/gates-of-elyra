defmodule Server.Items.WaterTool do
  @moduledoc """
  What the pan, the crab pot and the magnet all check before they do anything (docs/shops-kit.md): you have the
  tool, this world allows it and allows fishing at all, you're standing somewhere (the server's own `pos`) at or
  by the water. And the spot: a coarse cell of the bank (`cell/2`, the twin of the client's `WaterTools.cell`),
  which is what gets "worked over" for a while, so people wander along.
  """
  alias Server.{Catalog, Fishing, ItemHook, Water}

  # How far from the water you may stand (the client asks for about 40; positions lag a little).
  @bank 72.0

  @doc "`:ok`, or `{:error, reason}`."
  def check(ctx, use, key) do
    cond do
      not ItemHook.holds?(ctx.user_id, key) -> {:error, "no_tool"}
      not (ItemHook.allowed?(ctx.core, use) and Fishing.allowed?(ctx.core)) -> {:error, "not_here"}
      not Water.near?(ctx.core, ctx.pos, @bank) -> {:error, "no_water"}
      true -> :ok
    end
  end

  @doc "The spot somebody is working, as a node id: `\"pan:3:-2\"` (a cell of the item's `cell` px)."
  def cell(use, [x, y]) do
    size = Catalog.attr(use, "cell", 64) * 1.0
    "#{use}:#{floor(x / size)}:#{floor(y / size)}"
  end

  @doc "Pick one of `[{what, weight}]` with a 0..1 number."
  def pick(table, uniform) do
    total = Enum.reduce(table, 0.0, fn {_, w}, a -> a + w end)
    target = min(max(uniform * 1.0, 0.0), 0.999_999) * total

    Enum.reduce_while(table, 0.0, fn {what, w}, acc ->
      if target < acc + w, do: {:halt, what}, else: {:cont, acc + w}
    end)
    |> case do
      n when is_number(n) -> table |> List.last() |> elem(0)
      what -> what
    end
  end

  @doc "What the client needs to say about one thing found."
  def found(key) do
    item = Catalog.get(key)

    %{key: key, name: item["name"], category: item["category"], color: item["color"]}
  end
end

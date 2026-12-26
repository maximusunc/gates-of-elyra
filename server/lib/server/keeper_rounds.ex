defmodule Server.KeeperRounds do
  @moduledoc """
  WHEN A KEEPER STEPS OUT (docs/bazaar-revamp-design.md, B-4), as a pure function of the shared clock, so the server and every
  screen agree with nothing sent: a keeper puts their sign on the counter, walks off to somewhere on their own terrace, stays a
  little, walks back and takes the sign down. While they're gone their shop is shut (`out?/3`; `Server.Shops`).

  The client's twin is `KeeperRounds` (gates-of-elyra/scripts/world/keeper_rounds.gd), held to the same vectors
  (gates-of-elyra/tests/world_fixtures/keeper_rounds_vectors.json).

  A world's spec has a `rounds` block:

      "rounds": {"slot_s": 270, "min_slots": 6, "speed": 46, "sign_s": 3.6, "unsign_s": 2.4,
                 "still": {"weekday": 2},
                 "terraces": [{"salt": 11, "keepers": [
                    {"shop": "tea", "trips": [{"path": [[0, 0], [40, 60]], "stay": [40, 120], "face": [0, 1]}]}]}]}

  Time is cut into slots. Each slot belongs to one keeper of a terrace (or to nobody), so there is never more than one away from
  a terrace, and nobody goes twice within `min_slots` slots. One slot in four nobody goes after all. On a `still` day (market
  day: `weekday` counts from Thursday, as the Bazaar's `fresh` block does, so 2 is Saturday) nobody leaves.
  """
  import Bitwise
  alias Server.DayClock

  @doc "Whether shop `id`'s keeper is out (from the moment the sign goes up until it comes down)."
  @spec out?(map() | nil, String.t(), integer()) :: boolean()
  def out?(core, id, ms), do: trip(core, id, ms) != nil

  @doc """
  The trip shop `id`'s keeper is on at `ms`: `%{trip, elapsed_ms, total_ms, walk_ms, stay_ms}`, or nil while they're in.
  """
  @spec trip(map() | nil, String.t(), integer()) :: map() | nil
  def trip(core, id, ms) do
    with %{} = cfg <- is_map(core) && core["rounds"],
         {t, i, n} <- find(cfg["terraces"], id) do
      slot = round(num(cfg, "slot_s", 270) * 1000)
      slots = max(trunc(num(cfg, "min_slots", 6)), n)
      k = Integer.floor_div(ms, slot)

      if Integer.mod(k, slots) == i and not still?(cfg, k * slot) do
        going(cfg, Enum.at(t["keepers"], i), DayClock.mix(k, trunc(num(t, "salt", 0))), ms - k * slot, slot)
      end
    else
      _ -> nil
    end
  end

  defp going(cfg, keeper, h, into, slot) do
    trips = List.wrap(keeper["trips"])

    if trips == [] or rem(h, 4) == 0 do
      nil
    else
      which = rem(h >>> 3, length(trips))
      t = Enum.at(trips, which)
      walk = round(length_of(t["path"]) / max(num(cfg, "speed", 46), 1) * 1000)
      sign = round((num(cfg, "sign_s", 3.6) + num(cfg, "unsign_s", 2.4)) * 1000)
      [lo, hi] = t["stay"] || [40, 120]
      stay = round((lo + rem(h >>> 7, 1000) / 1000 * (hi - lo)) * 1000)
      # (it always fits in its slot, with a little to spare)
      stay = max(0, min(stay, slot - 5000 - sign - 2 * walk))
      total = sign + 2 * walk + stay
      start = trunc(rem(h >>> 17, 1000) * max(0, slot - 5000 - total) / 1000)

      if into >= start and into < start + total,
        do: %{trip: which, elapsed_ms: into - start, total_ms: total, walk_ms: walk, stay_ms: stay}
    end
  end

  defp still?(cfg, ms), do: get_in(cfg, ["still", "weekday"]) == Integer.mod(DayClock.day_of(ms), 7)

  defp find(terraces, id) do
    Enum.find_value(List.wrap(terraces), fn t ->
      keepers = List.wrap(t["keepers"])
      i = Enum.find_index(keepers, &(&1["shop"] == id))
      if i, do: {t, i, length(keepers)}
    end)
  end

  defp length_of(path) when is_list(path) do
    path
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.reduce(0.0, fn [[ax, ay], [bx, by]], d -> d + :math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)) end)
  end

  defp length_of(_), do: 0.0

  defp num(m, k, d), do: if(is_number(m[k]), do: m[k], else: d)
end

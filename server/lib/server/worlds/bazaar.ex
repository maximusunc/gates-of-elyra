defmodule Server.Worlds.Bazaar do
  @moduledoc """
  THE BAZAAR's own server hook (docs/worlds/bazaar.md, docs/world-kit.md "Your own world director"): the shared parts of
  living in the market. The spec's `bazaar` block holds the stalls, the pitches and the numbers. Nothing here touches the
  market's trade (the fishmonger, the tinker, the carpenter, the dye shop and player trading are unchanged).

    * CRYING THE WARES (`cry`): `cry` `{stall}`, standing by a minded stall, calls out for it. Your voice is held
      `warm_seconds` (`bz_cry:<stall>:<user_id>`); the more voices held at one stall, the bigger the crowd every screen
      draws there. Broadcasts `cried` `{stall, by, name, criers, left_ms}`. The first cry of a UTC day is thanked with
      `coins` (once a day, ledgered by a fixed correlation id): `cry_paid` `{coins, balance}`. Refusals `cry_refused`
      `{reason}` ("no_stall", "away", "too_soon").
    * THE TRAVELLERS' PITCHES (`pitches`): `pitch_set` `{stall}` at an empty pitch lays out what you carry from other
      worlds (one thing from each, up to `max_items`, chosen here from your real inventory; nothing is taken from you),
      held `hold_seconds` under your name (`bz_pitch:<stall>:<user_id>:<keys>:<name>`); one pitch each, so setting out
      at another moves you. `pitch_pack` `{stall}` packs yours away. Broadcasts `pitch` `{stall, by, name, items,
      left_ms}` (`by` "" when it's free again); refusals `pitch_refused` `{reason}` ("no_pitch", "away", "taken",
      "nothing", "too_soon").
    * on joining: `crowds` `{crowds: [%{stall, criers, left_ms}]}` and `pitches` `{pitches: [...]}`.

  Shared state lives in `Server.Lamps`' "this id, warm until then" table (its public API, unchanged), so a restart
  clears the crowds and the pitches: both are an evening's things.
  """
  use Server.WorldHook, world: "bazaar"
  alias Server.{Economy, Lamps}

  @currency "coins"
  @cry_gap_ms 2500
  @pitch_gap_ms 800

  # ── the pure rules (the client's BzAlmanac twins, held to the same vectors) ──

  @doc "How many shoppers `criers` voices draw (BzAlmanac.crowd_size)."
  def crowd_size(criers, _cry) when criers <= 0, do: 0

  def crowd_size(criers, cry),
    do: min(trunc(num(cry, "base", 2)) + trunc(num(cry, "per_crier", 2)) * criers, trunc(num(cry, "max_crowd", 7)))

  @doc "The world a thing came from (BzAlmanac.world_of): a built-in key's world, its prefix's, \"fish\" for a rare fish, or \"\"."
  def world_of(key, category, pitches) when is_binary(key) do
    keys = pitches["keys"] || %{}
    worlds = pitches["worlds"] || %{}

    cond do
      Map.has_key?(keys, key) ->
        keys[key]

      (prefix = key |> String.split("_", parts: 2) |> hd()) != key and Map.has_key?(worlds, prefix) ->
        prefix

      category == "rare_fish" ->
        "fish"

      true ->
        ""
    end
  end

  def world_of(_key, _category, _pitches), do: ""

  @doc """
  What goes out on a pitch from an inventory (`Economy.inventory_summary/1` rows): one thing from each world you carry
  something from (the dearest of them, then the newest), the worlds in order of that thing's id, newest first, up to
  `max`. `[%{key, name, cat, color}]`.
  """
  def pick_wares(rows, pitches, max) do
    rows
    |> Enum.flat_map(fn row ->
      attrs = row[:attributes] || %{}
      key = attrs["key"]

      case is_binary(key) and (row[:quantity] || 0) > 0 and world_of(key, row[:category], pitches) do
        w when is_binary(w) and w != "" ->
          [%{world: w, id: row[:item_def_id] || 0, sell: num(attrs, "sell", 0), key: key, name: row[:name],
             cat: row[:category], color: attrs["color"] || [0.8, 0.8, 0.8]}]

        _ ->
          []
      end
    end)
    |> Enum.group_by(& &1.world)
    |> Enum.map(fn {_w, list} -> Enum.max_by(list, &{&1.sell, &1.id}) end)
    |> Enum.sort_by(& &1.id, :desc)
    |> Enum.take(max)
    |> Enum.map(&Map.take(&1, [:key, :name, :cat, :color]))
  end

  # ── the spec ──

  defp block(core, key), do: get_in(core, ["bazaar", key]) || %{}

  defp num(m, k, d) do
    case Map.get(m || %{}, k) do
      v when is_number(v) -> v
      _ -> d
    end
  end

  defp xy([x, y]) when is_number(x) and is_number(y), do: {x, y}
  defp xy(_), do: nil

  defp stall(core, id) when is_binary(id),
    do: Enum.find(block(core, "stalls") |> List.wrap(), &(is_map(&1) and &1["id"] == id))

  defp stall(_core, _id), do: nil

  defp pitch(core, id) when is_binary(id),
    do: Enum.find(List.wrap(block(core, "pitches")["stalls"]), &(is_map(&1) and &1["id"] == id))

  defp pitch(_core, _id), do: nil

  defp warm_ms(cfg, key, default_s), do: round(num(cfg, key, default_s) * 1000)

  # ── the shared state, read from the warm-until table ──

  @doc "The crowds now: `[%{stall, criers, left_ms}]` (left_ms: until the last voice there fades)."
  def crowds(world_id) do
    for %{id: "bz_cry:" <> rest, left_ms: l} <- Lamps.lit(world_id),
        [s, _uid] <- [String.split(rest, ":", parts: 2)] do
      {s, l}
    end
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
    |> Enum.map(fn {s, ls} -> %{stall: s, criers: length(ls), left_ms: Enum.max(ls)} end)
    |> Enum.sort_by(& &1.stall)
  end

  defp crowd(world_id, stall_id), do: Enum.find(crowds(world_id), &(&1.stall == stall_id))

  @doc "The pitches held now: `[%{stall, by, name, keys, left_ms, id}]`."
  def pitches(world_id) do
    for %{id: "bz_pitch:" <> rest = id, left_ms: l} <- Lamps.lit(world_id),
        [s, uid, keys, name] <- [String.split(rest, ":", parts: 4)] do
      %{stall: s, by: uid, name: name, keys: String.split(keys, ",", trim: true), left_ms: l, id: id}
    end
  end

  # The items a pitch shows, rebuilt from the keys it holds (names and colours from the item definitions).
  defp pitch_payload(%{stall: s, by: by, name: name, keys: keys, left_ms: l}) do
    defs = item_defs(keys)
    items = for k <- keys, d = defs[k], d != nil, do: d
    %{stall: s, by: by, name: name, items: items, left_ms: l}
  end

  defp item_defs([]), do: %{}

  defp item_defs(keys) do
    import Ecto.Query

    Server.Repo.all(
      from(d in Server.ItemDefinition,
        where: fragment("?->>'key'", d.base_attributes) in ^keys,
        select: %{name: d.name, category: d.category, attributes: d.base_attributes}
      )
    )
    |> Map.new(fn d ->
      k = d.attributes["key"]
      {k, %{key: k, name: d.name, cat: d.category, color: d.attributes["color"] || [0.8, 0.8, 0.8]}}
    end)
  end

  # ── events ──

  @impl true
  def handle("cry", %{"stall" => id}, ctx) when is_binary(id) do
    cfg = block(ctx.core, "cry")
    st = stall(ctx.core, id)

    cond do
      st == nil or xy(st["holder_at"]) == nil -> [{:push, "cry_refused", %{reason: "no_stall"}}]
      too_soon?(ctx, :last_cry, @cry_gap_ms) -> [{:push, "cry_refused", %{reason: "too_soon"}}]
      not Server.WorldHook.near?(ctx.pos, xy(st["holder_at"]), num(cfg, "reach", 62) + 24) -> [{:push, "cry_refused", %{reason: "away"}}]
      true ->
        life = warm_ms(cfg, "warm_seconds", 120)
        Lamps.light(ctx.world_id, "bz_cry:#{id}:#{ctx.user_id}", life)
        c = crowd(ctx.world_id, id) || %{criers: 1, left_ms: life}
        paced = {:state, Map.put(ctx.state, :last_cry, ctx.now)}
        cried = {:broadcast, "cried", %{stall: id, by: ctx.user_id, name: ctx.name, criers: c.criers, left_ms: c.left_ms}}

        case pay(ctx, num(cfg, "coins", 4)) do
          {:ok, coins, balance} -> [cried, {:push, "cry_paid", %{coins: coins, balance: balance}}, paced]
          _ -> [cried, paced]
        end
    end
  end

  def handle("cry", _p, _ctx), do: [{:push, "cry_refused", %{reason: "no_stall"}}]

  def handle("pitch_set", %{"stall" => id}, ctx) when is_binary(id) do
    cfg = block(ctx.core, "pitches")
    p = pitch(ctx.core, id)

    cond do
      p == nil or xy(p["at"]) == nil -> [{:push, "pitch_refused", %{reason: "no_pitch"}}]
      too_soon?(ctx, :last_pitch, @pitch_gap_ms) -> [{:push, "pitch_refused", %{reason: "too_soon"}}]
      not Server.WorldHook.near?(ctx.pos, xy(p["at"]), num(cfg, "reach", 52) + 24) -> [{:push, "pitch_refused", %{reason: "away"}}]
      true ->
        paced = {:state, Map.put(ctx.state, :last_pitch, ctx.now)}
        held = pitches(ctx.world_id)

        if Enum.any?(held, &(&1.stall == id and &1.by != ctx.user_id)) do
          [{:push, "pitch_refused", %{reason: "taken"}}, paced]
        else
          wares = pick_wares(Economy.inventory_summary(ctx.user_id), cfg, trunc(num(cfg, "max_items", 4)))

          if wares == [] do
            [{:push, "pitch_refused", %{reason: "nothing"}}, paced]
          else
            # one pitch each: whatever you held elsewhere (or here, before) gives way
            mine = Enum.filter(held, &(&1.by == ctx.user_id))
            for m <- mine, do: Lamps.light(ctx.world_id, m.id, 0)
            freed = for m <- mine, m.stall != id, do: {:broadcast, "pitch", %{stall: m.stall, by: "", name: "", items: [], left_ms: 0}}
            life = warm_ms(cfg, "hold_seconds", 900)
            name = String.replace(ctx.name || "", ":", " ")
            keys = Enum.map_join(wares, ",", & &1.key)
            Lamps.light(ctx.world_id, "bz_pitch:#{id}:#{ctx.user_id}:#{keys}:#{name}", life)
            freed ++ [{:broadcast, "pitch", %{stall: id, by: ctx.user_id, name: name, items: wares, left_ms: life}}, paced]
          end
        end
    end
  end

  def handle("pitch_pack", %{"stall" => id}, ctx) when is_binary(id) do
    case Enum.find(pitches(ctx.world_id), &(&1.stall == id and &1.by == ctx.user_id)) do
      nil ->
        [{:push, "pitch_refused", %{reason: "no_pitch"}}]

      m ->
        Lamps.light(ctx.world_id, m.id, 0)
        [{:broadcast, "pitch", %{stall: id, by: "", name: "", items: [], left_ms: 0}}]
    end
  end

  def handle("pitch_set", _p, _ctx), do: [{:push, "pitch_refused", %{reason: "no_pitch"}}]
  def handle("pitch_pack", _p, _ctx), do: [{:push, "pitch_refused", %{reason: "no_pitch"}}]
  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    [
      {:push, "crowds", %{crowds: crowds(ctx.world_id)}},
      {:push, "pitches", %{pitches: Enum.map(pitches(ctx.world_id), &pitch_payload/1)}}
    ]
  end

  # ── helpers ──

  defp too_soon?(ctx, key, gap) do
    last = Map.get(ctx.state, key)
    last != nil and ctx.now - last < gap
  end

  @doc "The ledger correlation id for `user_id`'s thanks for calling out in `world_id` on `day`: once a UTC day."
  def correlation(user_id, world_id, day) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, "bz_cry:#{user_id}:#{world_id}:#{day}")

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  defp pay(ctx, coins) do
    day = Server.DayClock.day_of(System.system_time(:millisecond))
    cid = correlation(ctx.user_id, ctx.world_id, day)
    coins = coins |> trunc() |> max(1) |> min(5)

    if Economy.granted?(ctx.user_id, cid) do
      {:error, "given"}
    else
      opts = [txn_type: "reward", context: %{"source" => "bz_cry", "day" => day}, correlation_id: cid]

      case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
        {:ok, balance} -> {:ok, coins, balance}
        {:error, _} -> {:error, "given"}
      end
    end
  end
end

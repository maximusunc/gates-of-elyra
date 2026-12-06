defmodule Server.Worlds.Ruin do
  @moduledoc """
  THE RUIN's own server hook for KEEPING THE SANCTUARY (docs/worlds/the-ruin.md): the parts of living in the Ruin that
  are shared or pay. The wards, the puzzle, the secret and the Waking are NOT here (Server.World and
  Server.RuinMechanisms, unchanged). The spec's `ru_life` block holds the places and the numbers.

    * THE LAMPS: `lamp` `{id}` lights cold wall sconce `id` (or tops up a burning one) for everyone, when you stand
      within `server_reach` of it and some fire burns within `fire.range` of it (a torch; another lit sconce; the
      Cistern's brazier while its ward is open): your companion carried the flame from there. It burns `burn_s`, kept
      in `Server.Lamps` as `ru_sc:<id>` (it outlasts the wards' reset when the world empties; a server restart puts
      them all out). Broadcasts `sconce` `{id, left_ms, by, name}`. The first flame of a UTC day pays `coins`, once,
      ledgered: pushes `flame_paid` `{coins, balance}`. Refusals `lamp_refused` `{id, reason}`: "sconce", "away",
      "no_fire", "too_soon".
    * RUBBINGS: `rub` `{id}` takes a rubbing of carving `id` while it is lit (`carving_lit?/2`: a torch or the day; a
      named sconce burning; a ward open; the grove's light resting on it, by the clock; the Rite you just walked), when
      you stand within `rubbing.reach` of it: takes one `ru_charcoal`, gives one `ru_rubbing`, once per carving per
      player (the ledger's correlation id `ru_rub:<user>:<carving>` remembers which). Pushes `rubbed` `{id, again}` and
      the bag. Refusals `rub_refused` `{id, reason}`: "carving", "away", "dark", "charcoal", "too_soon".
    * THE RITE: `rite` (you walked the Procession to its end) lights the Rite carving for you for `procession.rite_s`,
      if the server last saw you at the colonnade's far end. Nothing is paid.
    * GROVE-LILIES: `lily` `{k}` picks the lily at resting place `k` while the light rests there (`grove_rest/2`, the
      client's RuGroveLight twin, with `grace_s`), standing by it, once per place per visit: one `ru_grove_lily`.
      Pushes `lily_picked` `{k}`. Refusals `lily_refused` `{k, reason}`: "place", "away", "closed", "picked".
    * THE WARDEN'S POST: `lay` lays a lily at the foot of the last Warden's lantern, while the great door stands open
      and you stand by it: takes one `ru_grove_lily`. Up to `lantern.max` lie for everyone, each fading after
      `lantern.fade_s` (`ru_ly:<ms>:<user>:<name>` in Server.Lamps). Broadcasts `lilies` `{lilies: [{name}]}`, newest
      first. Refusals `lay_refused` `{reason}`: "shut", "away", "lily", "too_soon".
    * THE TALLY: `passed` (a client saw the great door open just now) counts the opening ONCE, whoever sends it: a
      marker `ru_tally_open` in Server.Lamps, set under a global lock and cleared on a join once the door is shut again
      (the wards reset when the world empties). `ru_tally` counts openings and `ru_tally_two` those whose plates were
      held by two different players' companions (`Server.World.ward_holders/2`), in `world_counters`, for good.
      Broadcasts `tally` `{n, two, by}` (`by`: who held the plates, so their marks read fresh).
    * on joining: `ruin` `{sconces: [{id, left_ms}], burn_ms, lilies: [{name}], tally: {n, two}, rubbed: [id]}`.
  """
  use Server.WorldHook, world: "the-ruin"
  import Ecto.Query
  alias Server.{Economy, Lamps, LedgerEntry, Repo, WorldCounter, WorldItems}

  @currency "coins"
  @lamp_gap_ms 1500
  @rub_gap_ms 2000
  @lay_gap_ms 1500
  @open_key "ru_tally_open"
  @open_ms 6 * 3_600_000
  @slack 14

  # ── the pure rules (the client's RuGroveLight and RuKeeping twins) ──

  @doc "The grove light's resting place at `unix_ms` (RuGroveLight.resting), or -1 while it moves."
  @spec grove_rest(integer(), map()) :: integer()
  def grove_rest(unix_ms, cfg) do
    n = max(1, length(cfg["places"] || []))
    seg = max(1, div(trunc(num(cfg, "period_s", 1440) * 1000), n))
    rest = trunc(num(cfg, "rest_s", 180) * 1000) |> max(0) |> min(seg)
    ph = Integer.mod(unix_ms + trunc(num(cfg, "salt_s", 0) * 1000), n * seg)
    k = div(ph, seg)
    u = rem(ph, seg)
    if u < rest or rest >= seg, do: k, else: -1
  end

  @doc """
  Whether a carving lit by any of `lit_by` is lit (RuKeeping.carving_lit): `st` is
  `%{sconces: MapSet, wards: MapSet, grove: k | -1, rite: bool}`.
  """
  @spec carving_lit?(list(), map()) :: boolean()
  def carving_lit?(lit_by, st) do
    Enum.any?(lit_by || [], fn
      "torch" -> true
      "day" -> true
      "rite" -> st.rite == true
      "sconce:" <> id -> MapSet.member?(st.sconces, id)
      "ward:" <> id -> MapSet.member?(st.wards, id)
      "grove:" <> k -> Integer.to_string(st.grove) == k
      _ -> false
    end)
  end

  defp life(core), do: (core || %{})["ru_life"] || %{}
  defp block(core, key), do: life(core)[key] || %{}

  defp num(m, k, d) do
    case (m || %{})[k] do
      v when is_number(v) -> v
      _ -> d
    end
  end

  defp xy([x, y]) when is_number(x) and is_number(y), do: {x, y}
  defp xy(_), do: nil

  defp near?(_pos, nil, _r), do: false
  defp near?(pos, at, r), do: Server.WorldHook.near?(pos, at, r)

  defp dist2({ax, ay}, {bx, by}), do: (ax - bx) * (ax - bx) + (ay - by) * (ay - by)

  defp unix_now, do: System.system_time(:millisecond)

  defp paced?(state, key, now, gap) do
    case Map.get(state, key) do
      nil -> true
      t -> now - t >= gap
    end
  end

  defp item_id(key), do: Map.get(WorldItems.ids([key]), key)

  # ── the lamps ──

  @impl true
  def handle("lamp", %{"id" => id}, ctx) when is_binary(id) do
    life = life(ctx.core)
    sconce = Enum.find(life["sconces"] || [], &(&1["id"] == id))

    cond do
      sconce == nil ->
        [{:push, "lamp_refused", %{id: id, reason: "sconce"}}]

      not paced?(ctx.state, :lamp_t, ctx.now, @lamp_gap_ms) ->
        [{:push, "lamp_refused", %{id: id, reason: "too_soon"}}]

      not near?(ctx.pos, xy(sconce["at"]), num(life, "server_reach", 320)) ->
        [{:push, "lamp_refused", %{id: id, reason: "away"}}]

      not fire_near?(ctx, life, sconce) ->
        [{:push, "lamp_refused", %{id: id, reason: "no_fire"}}]

      true ->
        burn = round(num(life, "burn_s", 10_800) * 1000)
        Lamps.light(ctx.world_id, "ru_sc:" <> id, burn)

        [{:broadcast, "sconce", %{id: id, left_ms: burn, by: ctx.user_id, name: ctx.name}},
         {:state, Map.put(ctx.state, :lamp_t, ctx.now)}] ++ pay_flame(ctx, life)
    end
  end

  def handle("lamp", _p, _ctx), do: [{:push, "lamp_refused", %{reason: "sconce"}}]

  # ── rubbings ──

  def handle("rub", %{"id" => id}, ctx) when is_binary(id) do
    cfg = block(ctx.core, "rubbing")
    carving = Enum.find(block_list(ctx.core, "carvings"), &(&1["id"] == id))
    at = prop_at(ctx.core, id)
    cid = rub_correlation(ctx.user_id, id)

    cond do
      carving == nil or at == nil ->
        [{:push, "rub_refused", %{id: id, reason: "carving"}}]

      not paced?(ctx.state, :rub_t, ctx.now, @rub_gap_ms) ->
        [{:push, "rub_refused", %{id: id, reason: "too_soon"}}]

      not near?(ctx.pos, at, num(cfg, "reach", 60) + @slack) ->
        [{:push, "rub_refused", %{id: id, reason: "away"}}]

      not carving_lit?(carving["lit_by"], lit_state(ctx)) ->
        [{:push, "rub_refused", %{id: id, reason: "dark"}}]

      Economy.granted?(ctx.user_id, cid) ->
        [{:push, "rubbed", %{id: id, again: true}}, {:state, Map.put(ctx.state, :rub_t, ctx.now)}]

      true ->
        state = Map.put(ctx.state, :rub_t, ctx.now)

        case take_rubbing(ctx, id, cid) do
          :ok -> [{:push, "rubbed", %{id: id, again: false}}, :inventory, {:state, state}]
          {:error, :charcoal} -> [{:push, "rub_refused", %{id: id, reason: "charcoal"}}, {:state, state}]
          _ -> [{:push, "rub_refused", %{id: id, reason: "carving"}}, {:state, state}]
        end
    end
  end

  def handle("rub", _p, _ctx), do: [{:push, "rub_refused", %{reason: "carving"}}]

  def handle("rite", _p, ctx) do
    cfg = block(ctx.core, "procession")

    case {ctx.pos, cfg["rect"]} do
      {[x, y], [x0, y0, x1, y1]} when is_number(x) and is_number(y) ->
        end_x = num(cfg, "end_x", x1)

        if x >= end_x - 80 and x <= x1 + 40 and y >= y0 - 40 and y <= y1 + 40 and x >= x0,
          do: [{:state, Map.put(ctx.state, :rite_t, ctx.now)}],
          else: []

      _ ->
        []
    end
  end

  # ── grove-lilies ──

  def handle("lily", %{"k" => k}, ctx) when is_integer(k) do
    cfg = block(ctx.core, "grove")
    places = cfg["places"] || []
    picked = Map.get(ctx.state, :picked, MapSet.new())

    spot =
      with true <- k >= 0 and k < length(places),
           {x, y} <- xy(Enum.at(places, k)),
           [ox, oy] <- cfg["lily_off"] || [0, 0] do
        {x + ox, y + oy}
      else
        _ -> nil
      end

    cond do
      spot == nil ->
        [{:push, "lily_refused", %{k: k, reason: "place"}}]

      MapSet.member?(picked, k) ->
        [{:push, "lily_refused", %{k: k, reason: "picked"}}]

      not near?(ctx.pos, spot, num(cfg, "reach", 46) + @slack) ->
        [{:push, "lily_refused", %{k: k, reason: "away"}}]

      not grove_on?(cfg, k) ->
        [{:push, "lily_refused", %{k: k, reason: "closed"}}]

      true ->
        id = item_id("ru_grove_lily")

        result =
          if id,
            do: Economy.grant_stack(ctx.user_id, id, 1, txn_type: "reward", context: %{"source" => "ru_lily", "k" => k}),
            else: {:error, :no_item}

        case result do
          {:ok, _} ->
            [{:push, "lily_picked", %{k: k}}, :inventory, {:state, Map.put(ctx.state, :picked, MapSet.put(picked, k))}]

          _ ->
            [{:push, "lily_refused", %{k: k, reason: "place"}}]
        end
    end
  end

  def handle("lily", %{"k" => k} = p, ctx) when is_float(k) and k == trunc(k),
    do: handle("lily", Map.put(p, "k", trunc(k)), ctx)

  def handle("lily", _p, _ctx), do: [{:push, "lily_refused", %{reason: "place"}}]

  # ── the Warden's post ──

  def handle("lay", _p, ctx) do
    cfg = block(ctx.core, "lantern")

    cond do
      not paced?(ctx.state, :lay_t, ctx.now, @lay_gap_ms) ->
        [{:push, "lay_refused", %{reason: "too_soon"}}]

      not ward_open?(ctx.world_id, "paired_hall") ->
        [{:push, "lay_refused", %{reason: "shut"}}]

      not near?(ctx.pos, xy(cfg["foot"]), num(cfg, "reach", 80) + @slack) ->
        [{:push, "lay_refused", %{reason: "away"}}]

      true ->
        state = Map.put(ctx.state, :lay_t, ctx.now)
        id = item_id("ru_grove_lily")
        opts = [txn_type: "sink", context: %{"source" => "ru_lay"}]

        case id && Economy.consume(ctx.user_id, id, 1, opts) do
          {:ok, _} ->
            fade = round(num(cfg, "fade_s", 86_400) * 1000)
            stamp = unix_now() |> Integer.to_string() |> String.pad_leading(15, "0")
            Lamps.light(ctx.world_id, "ru_ly:#{stamp}:#{ctx.user_id}:#{ctx.name}", fade)
            lilies = trim_lilies(ctx.world_id, round(num(cfg, "max", 9)))
            [{:broadcast, "lilies", %{lilies: lilies}}, :inventory, {:state, state}]

          _ ->
            [{:push, "lay_refused", %{reason: "lily"}}, {:state, state}]
        end
    end
  end

  # ── the Tally ──

  def handle("passed", _p, ctx) do
    if ward_open?(ctx.world_id, "paired_hall") do
      holders = holders(ctx.world_id)

      counted =
        :global.trans({{__MODULE__, :tally}, ctx.world_id}, fn ->
          if Lamps.warm?(ctx.world_id, @open_key) do
            nil
          else
            Lamps.light(ctx.world_id, @open_key, @open_ms)
            two = if length(holders) >= 2, do: 1, else: 0
            bump(ctx.world_id, "ru_tally", 1)
            if two > 0, do: bump(ctx.world_id, "ru_tally_two", 1)
            true
          end
        end)

      if counted == true do
        {n, two} = tally(ctx.world_id)
        by = if holders == [], do: [ctx.user_id], else: holders
        [{:broadcast, "tally", %{n: n, two: two, by: by}}]
      else
        []
      end
    else
      []
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    # The door shut again (the wards reset when the world emptied): the next opening is a new one.
    if not ward_open?(ctx.world_id, "paired_hall") and Lamps.warm?(ctx.world_id, @open_key),
      do: Lamps.light(ctx.world_id, @open_key, 0)

    [{:push, "ruin", snapshot(ctx)}]
  end

  @doc "What's shared in the Ruin right now, for a newcomer (the join push)."
  def snapshot(ctx) do
    lit = Lamps.lit(ctx.world_id)
    {n, two} = tally(ctx.world_id)

    %{
      sconces: for(%{id: "ru_sc:" <> id, left_ms: l} <- lit, do: %{id: id, left_ms: l}),
      burn_ms: round(num(life(ctx.core), "burn_s", 10_800) * 1000),
      lilies: lilies(lit),
      tally: %{n: n, two: two},
      rubbed: rubbed(ctx.user_id, block_list(ctx.core, "carvings"))
    }
  end

  # ── helpers ──

  defp block_list(core, key) do
    case life(core)[key] do
      l when is_list(l) -> l
      _ -> []
    end
  end

  defp prop_at(core, id) do
    Enum.find_value((core || %{})["props"] || [], fn p -> if p["id"] == id, do: xy(p["position"]) end)
  end

  defp wards(world_id) do
    try do
      Server.World.wards(world_id)
    catch
      :exit, _ -> []
    end
  end

  defp ward_open?(world_id, id), do: Enum.any?(wards(world_id), &(to_string(&1[:id] || &1["id"]) == id and (&1[:open] || &1["open"]) == true))

  defp holders(world_id) do
    try do
      Server.World.ward_holders(world_id, "paired_hall")
    catch
      :exit, _ -> []
    end
  end

  defp grove_on?(cfg, k) do
    now = unix_now()
    grace = round(num(cfg, "grace_s", 6) * 1000)
    grove_rest(now, cfg) == k or grove_rest(now - grace, cfg) == k or grove_rest(now + grace, cfg) == k
  end

  defp lit_state(ctx) do
    lit = Lamps.lit(ctx.world_id)
    proc = block(ctx.core, "procession")
    rite_ms = round(num(proc, "rite_s", 60) * 1000) + 10_000
    rite_t = Map.get(ctx.state, :rite_t)
    grove = block(ctx.core, "grove")
    now = unix_now()
    grace = round(num(grove, "grace_s", 6) * 1000)
    k = grove_rest(now, grove)
    k = if k < 0, do: grove_rest(now - grace, grove), else: k

    %{
      sconces: MapSet.new(for(%{id: "ru_sc:" <> id} <- lit, do: id)),
      wards: MapSet.new(for(w <- wards(ctx.world_id), (w[:open] || w["open"]) == true, do: to_string(w[:id] || w["id"]))),
      grove: k,
      rite: rite_t != nil and ctx.now - rite_t <= rite_ms
    }
  end

  # Some fire burning within `fire.range` of the sconce: a torch, another lit sconce, the brazier once its ward is open.
  defp fire_near?(ctx, life, sconce) do
    fire = life["fire"] || %{}
    range2 = num(fire, "range", 640) * num(fire, "range", 640)
    at = xy(sconce["at"])
    close? = fn p -> p != nil and dist2(at, p) <= range2 end
    torches = Enum.any?(fire["torches"] || [], &close?.(xy(&1["stand"])))

    torches or
      (fn ->
         lit = MapSet.new(for(%{id: "ru_sc:" <> id} <- Lamps.lit(ctx.world_id), do: id))

         others =
           Enum.any?(life["sconces"] || [], fn s ->
             s["id"] != sconce["id"] and MapSet.member?(lit, s["id"]) and close?.(xy(s["at"]))
           end)

         brazier = fire["brazier"] || %{}

         others or
           (close?.(xy(brazier["stand"])) and is_binary(brazier["ward"]) and ward_open?(ctx.world_id, brazier["ward"]))
       end).()
  end

  defp lilies(lit) do
    lit
    |> Enum.flat_map(fn
      %{id: "ru_ly:" <> rest} ->
        [stamp, _user, name] = String.split(rest, ":", parts: 3)
        [{stamp, name, "ru_ly:" <> rest}]

      _ ->
        []
    end)
    |> Enum.sort_by(&elem(&1, 0), :desc)
    |> Enum.map(fn {_s, name, _k} -> %{name: name} end)
  end

  # Keep the newest `max`; the oldest beyond it fade at once.
  defp trim_lilies(world_id, max) do
    keys =
      for(%{id: "ru_ly:" <> _ = id} <- Lamps.lit(world_id), do: id)
      |> Enum.sort(:desc)

    keys |> Enum.drop(max) |> Enum.each(&Lamps.light(world_id, &1, 0))
    lilies(Lamps.lit(world_id))
  end

  defp tally(world_id) do
    rows =
      Repo.all(
        from(c in WorldCounter,
          where: c.world_id == ^world_id and c.key in ["ru_tally", "ru_tally_two"],
          select: {c.key, c.value}
        )
      )
      |> Map.new()

    {Map.get(rows, "ru_tally", 0), Map.get(rows, "ru_tally_two", 0)}
  end

  defp bump(world_id, key, n) do
    now = DateTime.utc_now()

    Repo.insert_all(
      WorldCounter,
      [%{world_id: world_id, key: key, value: n, inserted_at: now, updated_at: now}],
      on_conflict: [inc: [value: n], set: [updated_at: now]],
      conflict_target: [:world_id, :key]
    )
  end

  defp rubbed(user_id, carvings) do
    by_cid = Map.new(carvings, fn c -> {rub_correlation(user_id, c["id"]), c["id"]} end)
    cids = Map.keys(by_cid)

    if cids == [] do
      []
    else
      Repo.all(
        from(l in LedgerEntry, where: l.to_user == ^user_id and l.correlation_id in ^cids, select: l.correlation_id)
      )
      |> Enum.uniq()
      |> Enum.map(&Map.get(by_cid, &1))
      |> Enum.reject(&is_nil/1)
      |> Enum.sort()
    end
  end

  # The charcoal for the paper: one stick taken, one rubbing given, in one transaction, once per carving.
  defp take_rubbing(ctx, carving, cid) do
    charcoal = item_id("ru_charcoal")
    rubbing = item_id("ru_rubbing")
    ctx_map = %{"source" => "ru_rub", "carving" => carving}

    if charcoal == nil or rubbing == nil do
      {:error, :no_item}
    else
      result =
        Repo.transaction(fn ->
          case Economy.consume(ctx.user_id, charcoal, 1, txn_type: "sink", context: ctx_map) do
            {:ok, _} -> :ok
            {:error, _} -> Repo.rollback(:charcoal)
          end

          case Economy.grant_stack(ctx.user_id, rubbing, 1, txn_type: "reward", context: ctx_map, correlation_id: cid) do
            {:ok, _} -> :ok
            {:error, r} -> Repo.rollback(r)
          end
        end)

      case result do
        {:ok, _} -> :ok
        {:error, r} -> {:error, r}
      end
    end
  end

  @doc "The ledger correlation id for `user_id`'s rubbing of `carving`: once per carving, for good."
  def rub_correlation(user_id, carving), do: uuid_of("ru_rub:#{user_id}:#{carving}")

  @doc "The ledger correlation id for `user_id`'s first flame in `world_id` on `day`: once a UTC day."
  def flame_correlation(user_id, world_id, day), do: uuid_of("ru_flame:#{user_id}:#{world_id}:#{day}")

  defp uuid_of(s) do
    <<a::binary-size(4), b::binary-size(2), c::binary-size(2), d::binary-size(2), e::binary-size(6), _::binary>> =
      :crypto.hash(:sha256, s)

    Enum.map_join([a, b, c, d, e], "-", &Base.encode16(&1, case: :lower))
  end

  # The first flame of a UTC day: a few coins, once, ledgered.
  defp pay_flame(ctx, life) do
    day = Server.DayClock.day_of(unix_now())
    cid = flame_correlation(ctx.user_id, ctx.world_id, day)
    coins = life |> num("coins", 4) |> trunc() |> max(0) |> min(10)

    if coins == 0 or Economy.granted?(ctx.user_id, cid) do
      []
    else
      opts = [txn_type: "reward", context: %{"source" => "ru_flame", "day" => day}, correlation_id: cid]

      case Economy.grant_currency(ctx.user_id, @currency, coins, opts) do
        {:ok, _} -> [{:push, "flame_paid", %{coins: coins, balance: Economy.balance(ctx.user_id, @currency)}}]
        _ -> []
      end
    end
  end
end

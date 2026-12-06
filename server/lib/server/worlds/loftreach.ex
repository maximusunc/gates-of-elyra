defmodule Server.Worlds.Loftreach do
  @moduledoc """
  LOFTREACH's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/loftreach.md): the one thing
  up there the server must decide, read from the spec's `loftreach.clouds.find` block.

    * `cloud_gift` `%{spot: i}`: take the tuft of cloudwool that came down on the island the high clouds drew over
      today. Which island that is, is a pure function of the UTC day (the find's `rule`, `Server.DayClock`, the same
      rule the client's LrSky.cloud_today reads), so the server checks it is today's island, that you are standing by
      the tuft (its own last-known position), and the day's ledger row (one tuft a UTC day, a fixed correlation id).
      Whether your companion's bird really read the picture first is the client's to show (the tuft only appears on
      your screen after it has), like the other worlds' "standing at it" secrets.
      `cloud_gift_ok` `%{coins, item, count, balance}`; `cloud_gift_refused` `%{reason}`: "not_today", "away",
      "given", "no_find", "too_soon".

  YOUR OWN KITE and PAPER BIRDS (the owner's yes of 2026-12-06; the spec's `loftreach.own_kite` and `paper_bird`,
  rules in `Server.Worlds.LrKite`):

    * `kite_make` `%{look: [s, c, t]}`: at the kite-maker's table (its prop, by the server's own position), a look made
      of the authored lists. Without a kite: `cost` coins into the tin and the kite into your bag with its look, in one
      ledgered transaction, then onto the item bar. With one: it is re-dressed, free. `kite_made` `%{look, made, coins,
      balance}` (then the bag and the bar), or `kite_refused` `%{reason}`: "away", "bad", "coins", "too_soon".
      Re-dressing a kite in the air tells everyone its new look.
    * `kite_fly` `%{on: true}`: you let your kite out (you must have one); everyone is told `kite_flying` `%{by, look}`
      (the look from your item, never the client's word). `%{on: false}`: reeled in, `kite_landed` `%{by}`. Refusals
      `kite_refused` `%{reason}`: "no_kite", "too_soon".
    * `bird_fold`: at the table, a paper bird into your bag (free, `max_held` at most) and onto the bar. `bird_folded`
      `%{held, paper}`, or `bird_refused` `%{reason}`: "away", "full", "too_soon".
    * `bird_release`: let one go where you stand (ledgered out of your bag; the bar's slot frees with the last one).
      Everyone is told `bird_flown` `%{by, name, at, seed, paper, t}`: the wind does the rest on every screen. Refusals
      `bird_refused` `%{reason}`: "none", "too_soon".

  `join/1` puts out any kite you left flying, then tells you `kites_up` `%{kites: [%{by, look}], mine: look | nil}`.
  """
  use Server.WorldHook, world: "loftreach"

  alias Server.{DailyFinds, Economy, Hotbar, WorldItems}
  alias Server.Worlds.LrKite

  @currency "coins"

  @doc "The cloud-tuft find from a spec's core (`loftreach.clouds.find`), parsed like a kit daily find, or nil."
  @spec cloud_find(map()) :: map() | nil
  def cloud_find(core) when is_map(core) do
    case get_in(core, ["loftreach", "clouds", "find"]) do
      f when is_map(f) ->
        %{"hangout" => %{"daily_finds" => [f]}} |> DailyFinds.config() |> List.first()

      _ ->
        nil
    end
  end

  def cloud_find(_core), do: nil

  @doc "The island the high clouds draw over on UTC `day` (an index into the find's spots), or -1."
  @spec cloud_island(map() | nil, integer()) :: integer()
  def cloud_island(nil, _day), do: -1

  def cloud_island(find, day) do
    case DailyFinds.today(find, day) do
      [i | _] -> i
      _ -> -1
    end
  end

  @impl true
  def handle("cloud_gift", %{"spot" => i}, ctx) when is_integer(i) do
    find = cloud_find(ctx.core)
    last = Map.get(ctx.state, :last_cloud)
    day = Server.DayClock.today()

    if DailyFinds.allow?(last, ctx.now) do
      state = Map.put(ctx.state, :last_cloud, ctx.now)

      case DailyFinds.judge(find, i, day, ctx.pos) do
        :ok ->
          cid = DailyFinds.correlation(ctx.user_id, ctx.world_id, find, day, i)

          case DailyFinds.claim(ctx.user_id, find, cid, @currency, %{
                 "world" => ctx.world_id,
                 "cloud" => i
               }) do
            {:ok, paid} ->
              [{:push, "cloud_gift_ok", paid}, :inventory, {:state, state}]

            {:error, :given} ->
              [{:push, "cloud_gift_refused", %{reason: "given"}}, {:state, state}]

            {:error, _} ->
              [{:push, "cloud_gift_refused", %{reason: "no_find"}}, {:state, state}]
          end

        {:error, reason} ->
          [{:push, "cloud_gift_refused", %{reason: reason}}, {:state, state}]
      end
    else
      [{:push, "cloud_gift_refused", %{reason: "too_soon"}}]
    end
  end

  # ── your own kite ──

  def handle("kite_make", %{"look" => look}, ctx) do
    cfg = block(ctx.core, "own_kite")
    kite = item_id(ctx.core, "lr_kite")
    enc = LrKite.encode(look)

    cond do
      too_soon?(ctx, :last_kite, 600) ->
        [{:push, "kite_refused", %{reason: "too_soon"}}]

      kite == nil or not LrKite.valid?(look, LrKite.sizes(cfg)) ->
        [{:push, "kite_refused", %{reason: "bad"}}, stamp(ctx, :last_kite)]

      not at_table?(ctx, cfg) ->
        [{:push, "kite_refused", %{reason: "away"}}, stamp(ctx, :last_kite)]

      LrKite.look(ctx.user_id, kite) != nil ->
        :ok = LrKite.restyle(ctx.user_id, kite, enc)
        flying = Enum.any?(LrKite.fliers(ctx.world_id), &(&1.by == ctx.user_id))
        if flying, do: LrKite.fly(ctx.world_id, ctx.user_id, enc, fly_ms())

        [{:push, "kite_made", %{look: enc, made: false, coins: 0, balance: Economy.balance(ctx.user_id, "coins")}}] ++
          if(flying, do: [{:broadcast, "kite_flying", %{by: ctx.user_id, look: enc}}], else: []) ++
          [stamp(ctx, :last_kite)]

      true ->
        cost = int(cfg["cost"], 5, 0, 20)

        case LrKite.make(ctx.user_id, kite, enc, cost, %{"world" => ctx.world_id}) do
          {:ok, balance} ->
            Hotbar.place(ctx.user_id, kite)

            [
              {:push, "kite_made", %{look: enc, made: true, coins: cost, balance: balance}},
              :inventory,
              :hotbar,
              stamp(ctx, :last_kite)
            ]

          {:error, :have} ->
            [{:push, "kite_refused", %{reason: "bad"}}, stamp(ctx, :last_kite)]

          {:error, _} ->
            [{:push, "kite_refused", %{reason: "coins"}}, stamp(ctx, :last_kite)]
        end
    end
  end

  def handle("kite_fly", %{"on" => on}, ctx) when is_boolean(on) do
    kite = item_id(ctx.core, "lr_kite")
    enc = if kite, do: LrKite.look(ctx.user_id, kite)

    cond do
      on and too_soon?(ctx, :last_fly, 600) ->
        [{:push, "kite_refused", %{reason: "too_soon"}}]

      on and enc == nil ->
        [{:push, "kite_refused", %{reason: "no_kite"}}, stamp(ctx, :last_fly)]

      on ->
        LrKite.fly(ctx.world_id, ctx.user_id, enc, fly_ms())
        [{:broadcast, "kite_flying", %{by: ctx.user_id, look: enc}}, stamp(ctx, :last_fly)]

      true ->
        LrKite.land(ctx.world_id, ctx.user_id)
        [{:broadcast, "kite_landed", %{by: ctx.user_id}}]
    end
  end

  # ── a paper bird ──

  def handle("bird_fold", _payload, ctx) do
    cfg = block(ctx.core, "paper_bird")
    bird = item_id(ctx.core, "lr_paper_bird")
    max_held = int(cfg["max_held"], 3, 1, 9)

    cond do
      too_soon?(ctx, :last_fold, 800) ->
        [{:push, "bird_refused", %{reason: "too_soon"}}]

      bird == nil or not at_table?(ctx, cfg) ->
        [{:push, "bird_refused", %{reason: "away"}}, stamp(ctx, :last_fold)]

      Economy.owned_quantity(ctx.user_id, bird) >= max_held ->
        [{:push, "bird_refused", %{reason: "full"}}, stamp(ctx, :last_fold)]

      true ->
        {:ok, _} =
          Economy.grant_stack(ctx.user_id, bird, 1,
            txn_type: "craft",
            context: %{"source" => "lr_paper_bird", "world" => ctx.world_id}
          )

        Hotbar.place(ctx.user_id, bird)
        held = Economy.owned_quantity(ctx.user_id, bird)
        [{:push, "bird_folded", %{held: held, paper: paper(cfg)}}, :inventory, :hotbar, stamp(ctx, :last_fold)]
    end
  end

  def handle("bird_release", _payload, ctx) do
    cfg = block(ctx.core, "paper_bird")
    bird = item_id(ctx.core, "lr_paper_bird")

    cond do
      too_soon?(ctx, :last_release, 1_200) ->
        [{:push, "bird_refused", %{reason: "too_soon"}}]

      bird == nil or ctx.pos == nil ->
        [{:push, "bird_refused", %{reason: "none"}}, stamp(ctx, :last_release)]

      true ->
        ledger = [txn_type: "release", context: %{"source" => "lr_paper_bird", "world" => ctx.world_id}]

        case Economy.consume(ctx.user_id, bird, 1, ledger) do
          {:ok, left} ->
            if left == 0, do: Hotbar.remove(ctx.user_id, bird)
            bar = if left == 0, do: [:hotbar], else: []
            [x, y] = ctx.pos

            [
              {:broadcast, "bird_flown",
               %{by: ctx.user_id, name: ctx.name, at: [x, y], seed: :rand.uniform(1_000_000), paper: paper(cfg),
                 t: System.system_time(:millisecond)}},
              :inventory
            ] ++ bar ++ [stamp(ctx, :last_release)]

          {:error, _} ->
            [{:push, "bird_refused", %{reason: "none"}}, stamp(ctx, :last_release)]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    LrKite.land(ctx.world_id, ctx.user_id)
    kite = item_id(ctx.core, "lr_kite")
    mine = if kite, do: LrKite.look(ctx.user_id, kite)
    [{:push, "kites_up", %{kites: LrKite.fliers(ctx.world_id), mine: mine}}]
  end

  # ── helpers ──

  @fly_ms 20 * 60_000
  defp fly_ms, do: @fly_ms

  defp block(core, key) do
    case get_in(core, ["loftreach", key]) do
      %{} = b -> b
      _ -> %{}
    end
  end

  defp item_id(core, key) do
    Enum.find_value(WorldItems.from_core(core), fn it -> if it.key == key, do: it.id end)
  end

  defp at_table?(ctx, cfg) do
    id = cfg["table"]

    case Enum.find(List.wrap(ctx.core["props"]), &(is_map(&1) and &1["id"] == id)) do
      %{"position" => [x, y]} when is_number(x) and is_number(y) ->
        Server.WorldHook.near?(ctx.pos, {x, y}, int(cfg["reach"], 52, 10, 120) + 12)

      _ ->
        false
    end
  end

  defp paper(cfg) do
    LrKite.paper_today(Server.DayClock.today(), length(List.wrap(cfg["papers"])), int(cfg["salt"], 0, 0, 1_000_000))
  end

  defp too_soon?(ctx, key, gap) do
    case Map.get(ctx.state, key) do
      nil -> false
      last -> ctx.now - last < gap
    end
  end
  defp stamp(ctx, key), do: {:state, Map.put(ctx.state, key, ctx.now)}

  defp int(v, _default, lo, hi) when is_integer(v), do: v |> max(lo) |> min(hi)
  defp int(_v, default, _lo, _hi), do: default
end

defmodule Server.Items.Hammer do
  @moduledoc """
  THE HAMMER (docs/shops-kit.md). `i:hammer:strike` `{rock, good}`: one tap on a rock (`Server.LandSpots.rocks/1`). A tap in time
  with the last one's ring counts for more, so three good taps give what four unhurried ones do. -> `struck` (how far along),
  or `broke` with what came out (the rock is then worked for everyone for a while), or `no` with a reason. `good` is the
  client's word on its own timing: all it can save anybody is one tap.
  """
  use Server.ItemHook, use: "hammer"
  alias Server.{Effects, Harvest, LandFinds, LandSpots}

  @impl true
  def handle("strike", %{"rock" => id} = payload, ctx) when is_binary(id) do
    cfg = LandSpots.cfg("hammer")

    cond do
      not holds?(ctx.user_id, "hammer") or not allowed?(ctx.core, "hammer") -> []
      not paced(ctx, :tap, cfg["tap_gap_ms"]) -> []
      true -> strike(id, payload["good"] == true, cfg, ctx)
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp strike(id, good, cfg, ctx) do
    rock = Enum.find(LandSpots.rocks(ctx.core), &(&1.id == id))
    state = Map.put(ctx.state, :tap, ctx.now)

    cond do
      rock == nil -> no("no_rock")
      not near?(rock, ctx.pos, cfg) -> no("away")
      Harvest.down?(ctx.world_id, id) -> no("worked")
      LandFinds.capped?(ctx.user_id, "hammer") -> no("enough")
      true -> tap(rock, good, state, cfg, ctx)
    end
  end

  defp no(reason), do: [{:push, "no", %{reason: reason}}]

  defp near?(rock, [x, y], cfg) when is_number(x) and is_number(y),
    do: LandSpots.rock_gap(rock, x, y) <= cfg["reach"] + cfg["server_slack"]

  defp near?(_rock, _pos, _cfg), do: false

  defp tap(rock, good, state, cfg, ctx) do
    hits = Map.get(state, :hits, %{})

    progress =
      case hits[rock.id] do
        nil -> cfg["first"]
        p -> p + if(good, do: cfg["good"], else: cfg["off"])
      end

    cond do
      progress < cfg["need"] ->
        [
          {:state, Map.put(state, :hits, Map.put(hits, rock.id, progress))},
          {:push, "struck", %{rock: rock.id, progress: progress, need: cfg["need"], steady: Effects.active?(ctx.user_id, "steady")}}
        ]

      Harvest.take(ctx.world_id, rock.id, cfg["rest_ms"]) == :ok ->
        [
          {:state, Map.put(state, :hits, Map.delete(hits, rock.id))},
          {:push, "broke", %{rock: rock.id, got: spoils(ctx, cfg)}},
          {:harvested, rock.id, cfg["rest_ms"]},
          :inventory
        ]

      true ->
        no("worked")
    end
  end

  # Stone (a loose brick in a brick city), now and then clay, about one time in nine a geode.
  defp spoils(ctx, cfg) do
    uid = ctx.user_id
    brick = LandSpots.world_of(ctx.core) in cfg["brick_worlds"]
    n = 1 + if(:rand.uniform() < cfg["second_stone"], do: 1, else: 0) + LandFinds.extra(uid)
    main = LandFinds.give(uid, "hammer", if(brick, do: "loose_brick", else: "stone"), n)
    geode = if Effects.active?(uid, "lucky"), do: cfg["lucky_geode"], else: cfg["geode"]

    more =
      for {key, chance} <- [{"clay", cfg["clay"]}, {"geode", geode}], not brick, :rand.uniform() < chance,
          do: LandFinds.give(uid, "hammer", key, 1, true)

    [main | more]
  end
end

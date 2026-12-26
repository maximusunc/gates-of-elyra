defmodule Server.Items.CrabPot do
  @moduledoc """
  THE CRAB POT. `i:crab_pot:drop` with `at` (the water you face) sets it floating for everyone (`dropped`); it
  leaves your bag until hauled. `i:crab_pot:haul` by your own pot brings it back with whatever is in it (`hauled`,
  `gone` to everyone). Only one pot each: dropping a second brings the first home empty.
  """
  use Server.ItemHook, use: "crab_pot"
  alias Server.{Catalog, CrabPot, Economy, Effects, Hotbar, Repo, Tackle, Water}
  alias Server.Items.WaterTool

  # How far from you the pot can land, and how near it you stand to haul it.
  @reach 130.0
  @gap_ms 1_500

  @doc "What crawls into a pot: `[{key, weight}]`."
  def table(lucky) do
    l = if lucky, do: 1.6, else: 1.0
    [{"crab", 50.0}, {"snail", 35.0}, {"odd_bottle", 15.0 * l}]
  end

  @doc "A ripe pot's catch from 0..1 numbers: one thing, now and then two."
  def catch_of(u_two, u1, u2, lucky) do
    one = WaterTool.pick(table(lucky), u1)
    if u_two < if(lucky, do: 0.3, else: 0.2), do: [one, WaterTool.pick(table(lucky), u2)], else: [one]
  end

  @impl true
  def handle("drop", %{"at" => [x, y]}, ctx) when is_number(x) and is_number(y) do
    with :ok <- WaterTool.check(ctx, "crab_pot", "crab_pot"),
         true <- paced(ctx, :last, @gap_ms) || {:error, "too_soon"},
         true <- (Server.WorldHook.near?(ctx.pos, {x, y}, @reach) and Water.near?(ctx.core, [x, y], 32.0)) || {:error, "no_water"} do
      now = System.system_time(:millisecond)
      id = Catalog.id("crab_pot")

      {:ok, old} =
        Repo.transaction(fn ->
          old = CrabPot.get(ctx.user_id)
          {:ok, _} = Economy.consume(ctx.user_id, id, 1, context: %{"source" => "crab_pot"})

          if old do
            :ok = CrabPot.lift(ctx.user_id)
            {:ok, _} = Economy.grant_item(ctx.user_id, id, txn_type: "grant", context: %{"source" => "crab_pot_back"})
          end

          CrabPot.insert!(ctx.user_id, ctx.world_id, [x, y], ctx.name, now)
          old
        end)

      view = CrabPot.view(CrabPot.get(ctx.user_id), now)
      if old, do: Server.Endpoint.broadcast("world:" <> old.world_id, "i:crab_pot:gone", %{by: ctx.user_id})

      # Somebody who had two still has one in hand; somebody who had one gets the first back into the same slot.
      [{:state, Map.put(ctx.state, :last, ctx.now)}, {:broadcast, "dropped", view}] ++
        if(old, do: [{:push, "swapped", %{}}], else: []) ++ [:inventory, :hotbar]
    else
      {:error, reason} -> [{:push, "refused", %{reason: reason}}]
    end
  end

  def handle("haul", _payload, ctx) do
    with %CrabPot{} = pot <- CrabPot.get(ctx.user_id) || {:error, "no_pot"},
         true <- pot.world_id == ctx.world_id || {:error, "no_pot"},
         true <- Server.WorldHook.near?(ctx.pos, {pot.x, pot.y}, @reach) || {:error, "away"},
         true <- paced(ctx, :last, @gap_ms) || {:error, "too_soon"} do
      ripe = System.system_time(:millisecond) - pot.dropped_at >= CrabPot.ripe_ms()
      more = Tackle.more_today?(ctx.user_id, "crab_pot")

      got =
        if ripe and more,
          do: catch_of(:rand.uniform(), :rand.uniform(), :rand.uniform(), Effects.active?(ctx.user_id, "lucky")),
          else: []

      id = Catalog.id("crab_pot")

      result =
        Repo.transaction(fn ->
          case CrabPot.lift(ctx.user_id) do
            :ok ->
              {:ok, _} = Economy.grant_item(ctx.user_id, id, txn_type: "grant", context: %{"source" => "crab_pot_back"})
              for key <- got, do: give(ctx.user_id, key, 1, "crab_pot")

            {:error, :gone} ->
              Repo.rollback(:gone)
          end
        end)

      case result do
        {:ok, _} ->
          Hotbar.place(ctx.user_id, id)

          [{:state, Map.put(ctx.state, :last, ctx.now)},
           {:push, "hauled", %{got: Enum.map(got, &WaterTool.found/1), ripe: ripe, enough: not more}},
           {:broadcast, "gone", %{by: ctx.user_id}}, :inventory, :hotbar]

        {:error, :gone} ->
          []
      end
    else
      {:error, reason} -> [{:push, "refused", %{reason: reason}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []

  @impl true
  def join(ctx) do
    now = System.system_time(:millisecond)

    case CrabPot.in_world(ctx.world_id) do
      [] -> []
      pots -> [{:push, "pots", %{pots: Enum.map(pots, &CrabPot.view(&1, now))}}]
    end
  end
end

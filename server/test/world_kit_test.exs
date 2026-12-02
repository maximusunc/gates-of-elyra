defmodule Server.WorldKitTest do
  @moduledoc """
  THE WORLD KIT (docs/world-kit.md): the Dozewood pieces made general, on a tiny throwaway world ("kit_test") rather
  than a real one. Pure rules first, then the channel: a world's own items picked up, lamps of several prop types with
  their own warm time, a garden and a kettle that take the world's own items, a daily find, and a world hook.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, Lamps, UserSocket, WorldItems, Worlds}

  @items [
    %{"id" => 9901, "key" => "kt_petal", "name" => "Kit Petal", "category" => "material", "color" => [1, 0.5, 0.5],
      "sell" => 1, "pickup" => "a kit petal"},
    %{"id" => 9902, "key" => "kt_shell", "name" => "Kit Shell", "color" => [0.9, 0.9, 0.8]}
  ]

  @core %{
    "world_id" => "kit_test",
    "items" => @items,
    "pickups" => [
      %{"id" => "petal_a", "kind" => "kt_petal", "position" => [500, 0], "regrow_seconds" => 30},
      %{"id" => "petal_b", "kind" => "kt_petal", "position" => [520, 0]},
      %{"id" => "petal_c", "kind" => "kt_petal", "position" => [540, 0]},
      %{"id" => "nope", "kind" => "kt_shell", "position" => [560, 0]}
    ],
    "props" => [
      %{"id" => "brazier_1", "type" => "kt_brazier", "position" => [0, 300]},
      %{"id" => "stone_1", "type" => "kt_glowstone", "position" => [60, 300]},
      %{"id" => "bench_1", "type" => "kt_bench", "position" => [120, 300]}
    ],
    "hangout" => %{
      "lamps" => %{"types" => ["kt_brazier", "kt_glowstone"], "warm_seconds" => 120},
      "garden" => %{"spots" => [[0, 600], [20, 600]], "herbs" => 2, "kinds" => ["kt_bloom"], "seed_items" => ["kt_petal"]},
      "tea" => %{"kettle" => [300, 300], "herbs" => 2, "ingredients" => ["kt_petal"]},
      "daily_finds" => [
        %{"key" => "shell_heap", "spots" => [[-400, 0], [-500, 0]], "reach" => 50, "coins" => 3, "item" => "kt_shell", "count" => 2},
        %{"key" => "rare", "spots" => [[-600, 0]], "coins" => 2, "rule" => %{"occasional" => %{"every" => 100000, "salt" => 1}}},
        %{"key" => "bad key!", "spots" => [[0, 0]]}
      ]
    }
  }

  defp seed_kit_world(core \\ @core) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "kit-#{System.unique_integer([:positive])}",
        name: "Kit",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => core, "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  defp join_world(token, world_id) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _reply, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    socket
  end

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  setup do
    WorldItems.seed(WorldItems.from_core(@core))
    Server.Tea.seed_definitions()
    Server.Harvest.reset()
    Lamps.reset()
    Server.GardenBed.reset()
    :ok
  end

  describe "the rules" do
    test "a world's items: validated, its own ids, its pickups" do
      assert [%{id: 9901, key: "kt_petal", sell: 1, pickup: "a kit petal"}, %{id: 9902, category: "material", sell: nil}] =
               WorldItems.from_core(@core)

      bad = [%{"id" => 12, "key" => "low", "name" => "L"}, %{"id" => 2000, "key" => "Bad Key", "name" => "B"},
             %{"id" => 2001, "key" => "ok", "name" => ""}, "junk"]
      assert WorldItems.from_core(%{"items" => bad}) == []
      assert WorldItems.pickup_items(@core) == %{"kt_petal" => 9901}
      assert Server.Harvest.pickup_item(@core, "kt_petal") == 9901
      assert Server.Harvest.pickup_item(@core, "stone") == Server.Harvest.stone_id()
      assert Server.Harvest.pickup_item(%{}, "kt_petal") == nil
      assert Server.Harvest.pickup_regrow_ms(%{"regrow_seconds" => 30}) == 30_000
      assert Server.Harvest.pickup_regrow_ms(%{"regrow_seconds" => 1}) == Server.Harvest.pickup_regrow_ms()
    end

    test "two worlds can't claim one item id or key; the committed seeds don't" do
      a = %{"items" => [%{"id" => 3000, "key" => "aa_x", "name" => "X"}]}
      assert {:ok, [_]} = WorldItems.check_unique([{"a", a}])
      assert {:error, msg} = WorldItems.check_unique([{"a", a}, {"b", a}])
      assert msg =~ "3000"
      b = %{"items" => [%{"id" => 3001, "key" => "aa_x", "name" => "X"}]}
      assert {:error, msg2} = WorldItems.check_unique([{"a", a}, {"b", b}])
      assert msg2 =~ "aa_x"
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
    end

    test "lamps: several prop types, and the world's own warm time" do
      assert Lamps.lamp_types(@core) == ["kt_brazier", "kt_glowstone"]
      assert Lamps.lamps(@core) == %{"brazier_1" => {0, 300}, "stone_1" => {60, 300}}
      assert Lamps.warm_ms(@core) == 120_000
      assert Lamps.warm_ms(%{}) == Lamps.warm_ms()
      both = %{"hangout" => %{"lamps" => %{"type" => "a", "types" => ["b", "a"]}}}
      assert Lamps.lamp_types(both) == ["a", "b"]
      assert Lamps.lamp_type(both) == "a"
    end

    test "daily finds: parsed, today's spots, judged" do
      [heap, rare] = DailyFinds.config(@core)
      assert heap.key == "shell_heap" and heap.reach == 50.0 and heap.coins == 3 and heap.item == "kt_shell" and heap.count == 2
      assert DailyFinds.today(heap, 20786) == [0, 1]
      assert DailyFinds.judge(heap, 1, 20786, [-490, 10]) == :ok
      assert DailyFinds.judge(heap, 1, 20786, [-400, 0]) == {:error, "away"}
      assert DailyFinds.judge(heap, 5, 20786, [-500, 0]) == {:error, "no_find"}
      assert DailyFinds.judge(heap, -1, 20786, [-500, 0]) == {:error, "no_find"}
      assert DailyFinds.judge(nil, 0, 20786, [0, 0]) == {:error, "no_find"}
      # one day in 100000: certainly not today
      assert DailyFinds.judge(rare, 0, 20786, [-600, 0]) == {:error, "not_today"}
      assert DailyFinds.config(%{}) == []

      c1 = DailyFinds.correlation("u", "w", heap, 20786, 0)
      assert c1 == DailyFinds.correlation("u", "w", heap, 20786, 1)
      refute c1 == DailyFinds.correlation("u", "w", heap, 20787, 0)
      refute c1 == DailyFinds.correlation("u", "w2", heap, 20786, 0)
      per_spot = %{heap | per: "spot"}
      refute DailyFinds.correlation("u", "w", per_spot, 20786, 0) == DailyFinds.correlation("u", "w", per_spot, 20786, 1)
    end

    test "a world hook is found by the spec's world name" do
      assert Server.WorldHook.for_core(@core) == Server.Worlds.KitTest
      assert Server.WorldHook.for_core(%{"world_id" => "nowhere"}) == nil
      assert Server.WorldHook.valid_event?("ring") and not Server.WorldHook.valid_event?("Ring!")
    end
  end

  describe "the channel" do
    test "pick up a world's own item; it grows back on its own time" do
      w = seed_kit_world()
      s = join_world("kit-1", w)
      assert_push "welcome", %{id: uid}
      stand(s, 505, 0)
      push(s, "gather", %{"id" => "petal_a"})
      assert_push "harvested", %{id: "petal_a", left_ms: 30_000}
      assert_push "harvest_got", %{key: "kt_petal", name: "Kit Petal", total: 1}
      push(s, "gather", %{"id" => "nope"})
      assert_push "harvest_refused", %{id: "nope", reason: "no_pickup"}
      assert Economy.owned_quantity(uid, 9901) == 1
    end

    test "lamps of the world's types, warm for its own time" do
      w = seed_kit_world()
      s = join_world("kit-2", w)
      assert_push "lamps", %{lit: [], warm_ms: 120_000}
      stand(s, 30, 300)
      push(s, "light_lamp", %{"id" => "stone_1"})
      assert_push "lamp_lit", %{id: "stone_1", left_ms: 120_000}
      Process.sleep(450)
      push(s, "light_lamp", %{"id" => "bench_1"})
      assert_push "lamp_refused", %{reason: "no_lamp"}
    end

    test "the garden and the kettle take the world's own items" do
      w = seed_kit_world()
      s = join_world("kit-3", w)
      assert_push "welcome", %{id: uid}
      {:ok, _} = Economy.grant_stack(uid, 9901, 4)
      {:ok, _} = Economy.grant_stack(uid, 245, 5)

      stand(s, 0, 610)
      push(s, "plant_seed", %{"spot" => 0})
      assert_push "garden", %{full: false, plots: [%{spot: 0, kind: "kt_bloom"}]}
      assert Economy.owned_quantity(uid, 9901) == 2
      assert Economy.owned_quantity(uid, 245) == 5

      stand(s, 300, 310)
      push(s, "brew_tea", %{})
      assert_push "tea_brewed", %{cups: 1}
      assert Economy.owned_quantity(uid, 9901) == 0
      assert Economy.owned_quantity(uid, 245) == 5
    end

    test "a daily find: paid once a day, at a live spot, standing at it" do
      w = seed_kit_world()
      s = join_world("kit-4", w)
      assert_push "welcome", %{id: uid}
      before = Economy.balance(uid, "coins")

      push(s, "daily_find", %{"key" => "shell_heap", "spot" => 0})
      assert_push "daily_find_refused", %{key: "shell_heap", spot: 0, reason: "away"}
      Process.sleep(1_050)
      stand(s, -500, 10)
      push(s, "daily_find", %{"key" => "shell_heap", "spot" => 1})
      assert_push "daily_find_ok", %{key: "shell_heap", spot: 1, coins: 3, item: "kt_shell", count: 2, balance: bal}
      assert bal == before + 3
      assert_push "inventory", %{items: [_ | _] = items}
      assert Enum.any?(items, &(&1.key == "kt_shell" and &1.quantity == 2))
      push(s, "daily_find", %{"key" => "shell_heap", "spot" => 1})
      assert_push "daily_find_refused", %{reason: "too_soon"}
      Process.sleep(1_050)
      # once a day for the find, whichever spot
      stand(s, -400, 10)
      push(s, "daily_find", %{"key" => "shell_heap", "spot" => 0})
      assert_push "daily_find_refused", %{reason: "given"}
      Process.sleep(1_050)
      push(s, "daily_find", %{"key" => "rare", "spot" => 0})
      assert_push "daily_find_refused", %{reason: "not_today"}
      Process.sleep(1_050)
      push(s, "daily_find", %{"key" => "nothing", "spot" => 0})
      assert_push "daily_find_refused", %{reason: "no_find"}
      assert Economy.owned_quantity(uid, 9902) == 2
    end

    test "a world hook: its own events, its own state, and a word on joining" do
      w = seed_kit_world()
      s1 = join_world("kit-5", w)
      assert_push "w:bell", %{at: [100, 0], name: name}
      assert is_binary(name)
      assert_push "welcome", %{id: id1}

      push(s1, "w:ring", %{})
      assert_push "w:ring_refused", %{reason: "away"}
      stand(s1, 90, 0)
      push(s1, "w:ring", %{})
      assert_broadcast "w:rung", %{by: ^id1}
      assert_push "w:rung", %{by: ^id1}
      push(s1, "w:ring", %{})
      assert_push "w:ring_refused", %{reason: "too_soon"}
      push(s1, "w:Bad Name", %{})
      refute_push "w:ring_refused", _

      plain = seed_kit_world(%{"world_id" => "elsewhere"})
      s2 = join_world("kit-6", plain)
      assert_push "welcome", %{id: _}
      push(s2, "w:ring", %{})
      refute_push "w:rung", _
      refute_push "w:ring_refused", _
    end
  end
end

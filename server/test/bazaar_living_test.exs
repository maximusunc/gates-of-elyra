defmodule Server.BazaarLivingTest do
  @moduledoc """
  THE BAZAAR's "living in the market" (docs/worlds/bazaar.md), read from the committed seed: the stalls and pitches, the
  pure twins (held to the client's BzAlmanac vectors, tests/test_bz_almanac.gd), then the channel on a copy of the real
  world: calling out for a stall (a crowd for everyone, bigger with two voices, the thanks once a UTC day), and the
  travellers' pitches (your things from other worlds set out under your name, one pitch each, nothing taken from you).
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, UserSocket, Worlds}
  alias Server.Worlds.Bazaar

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "bazaar" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "bz-#{System.unique_integer([:positive])}",
        name: "Bazaar copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => core(), "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  defp join_world(token, world_id) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _reply, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    socket
  end

  defp stand(s, [x, y]) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  defp a_stall, do: hd(core()["bazaar"]["stalls"])
  defp a_pitch(i), do: Enum.at(core()["bazaar"]["pitches"]["stalls"], i)

  # The Bazaar's clock, set to `ms` for this test.
  defp at_ms(ms) do
    Application.put_env(:server, Bazaar, shift_ms: ms - System.system_time(:millisecond))
    on_exit(fn -> Application.delete_env(:server, Bazaar) end)
  end

  # the other worlds' own items, as the seed would have made them
  defp seed_items(worlds) do
    for {_slug, c} <- Server.Seeds.seed_cores(), c["world_id"] in worlds,
        do: Server.WorldItems.seed(Server.WorldItems.from_core(c))
  end

  setup do
    seed_items(["lanternfold", "drifthallow"])
    Server.Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Bazaar
    end

    test "every shop has its goods to call out, and its keeper their words" do
      b = core()["bazaar"]
      shops = Enum.map(core()["shops"], & &1["id"])
      assert length(shops) == 16
      assert Enum.sort(Enum.map(b["stalls"], & &1["id"])) == Enum.sort(shops)
      for s <- b["stalls"], do: assert(Map.has_key?(b["goods"], s["goods"]), s["id"])
      for id <- shops, do: assert(%{"home" => [_ | _], "out" => [_ | _], "back" => <<_, _::binary>>} = b["people"][id])
    end

    test "the pitches stand where their pictures do" do
      pitches = core()["bazaar"]["pitches"]["stalls"]
      assert length(pitches) == 4
      props = MapSet.new(core()["props"], & &1["id"])
      for p <- pitches, do: assert(MapSet.member?(props, p["id"]))
    end

    test "the twins: the client's vectors" do
      cry = %{"base" => 2, "per_crier" => 2, "max_crowd" => 7}
      assert Enum.map(0..4, &Bazaar.crowd_size(&1, cry)) == [0, 4, 6, 7, 7]
      p = core()["bazaar"]["pitches"]
      assert Bazaar.world_of("lf_cut_moth", "trinket", p) == "lf"
      assert Bazaar.world_of("moss_mint", "material", p) == "dz"
      assert Bazaar.world_of("golden_carp", "rare_fish", p) == "fish"
      assert Bazaar.world_of("minnow", "fish", p) == ""
      assert Bazaar.world_of("zz_thing", "material", p) == ""
    end

    test "what goes out on a pitch: one thing from each world, the dearest, newest worlds first" do
      p = core()["bazaar"]["pitches"]
      row = fn id, key, name, cat, sell -> %{item_def_id: id, name: name, category: cat, quantity: 1, attributes: %{"key" => key, "sell" => sell}} end

      rows = [
        row.(1180, "lf_offcut", "Paper Offcut", "material", 1),
        row.(1182, "lf_cut_moth", "Paper Moth", "trinket", 3),
        row.(1061, "dh_pinecone", "Pine Cone", "material", 1),
        row.(3, "minnow", "Minnow", "fish", 1),
        row.(1401, "ur_seed_cake", "Seed-cake", "food", 2),
        row.(1300, "rb_windfall_apple", "Windfall Apple", "food", 1),
        row.(1380, "tw_sequin", "Sequin", "material", 2)
      ]

      keys = Bazaar.pick_wares(rows, p, 4) |> Enum.map(& &1.key)
      assert keys == ["ur_seed_cake", "tw_sequin", "rb_windfall_apple", "lf_cut_moth"]
      assert Bazaar.pick_wares([row.(3, "minnow", "Minnow", "fish", 1)], p, 4) == []
    end
  end

  describe "the pedlar (the seed)" do
    test "the pedlar's days and roads (shared vector with tests/test_bz_almanac.gd)" do
      p = %{"every" => 4, "salt" => 1447, "roads" => [%{"stock" => ["bz_a", "bz_b"]}, %{"stock" => ["bz_c"]}, %{"stock" => ["bz_d", "bz_e", "bz_f"]}]}
      assert Enum.map([20793, 20794, 20799, 20800, 20806, 20810, 20811], &Bazaar.pedlar_road(&1, p)) == [-1, 2, 0, 2, 0, 1, -1]
      assert Enum.count(20000..20399, &(Bazaar.pedlar_road(&1, p) >= 0)) == 100
      assert Bazaar.pedlar_stock(20794, p) == ["bz_d", "bz_e", "bz_f"] and Bazaar.pedlar_stock(20793, p) == []
      assert Bazaar.pedlar_road(20794, %{}) == -1
    end

    test "her curios are the world's own items, in its block; every road has three, priced small" do
      items = Server.WorldItems.from_core(core())
      assert length(items) == 9
      assert Enum.all?(items, &(&1.id in 1440..1459 and String.starts_with?(&1.key, "bz_") and &1.category == "trinket" and &1.sell == nil))
      p = core()["bazaar"]["pedlar"]
      keys = MapSet.new(items, & &1.key)
      assert length(p["roads"]) == 3
      for r <- p["roads"], do: assert(length(r["stock"]) == 3 and Enum.all?(r["stock"], &MapSet.member?(keys, &1)))
      assert Enum.all?(p["prices"], fn {_k, v} -> v in 8..18 end)
      assert {:ok, _} = Server.WorldItems.check_unique(Server.Seeds.seed_cores())
    end
  end

  describe "the channel" do
    test "calling out: a crowd for everyone, bigger with two voices; thanked once a UTC day" do
      # (a market day, when no keeper steps out)
      at_ms(20_792 * 86_400_000 + 3_600_000)
      w = seed_copy()
      st = a_stall()
      s1 = join_world("bz-cry-1", w)
      assert_push "welcome", %{id: uid1}
      assert_push "w:crowds", %{crowds: []}
      s2 = join_world("bz-cry-2", w)
      assert_push "welcome", %{id: uid2}
      before = Economy.balance(uid1, "coins")

      push(s1, "w:cry", %{"stall" => st["id"]})
      assert_push "w:cry_refused", %{reason: "away"}

      stand(s1, st["holder_at"])
      Process.sleep(2600)
      push(s1, "w:cry", %{"stall" => st["id"]})
      assert_broadcast "w:cried", %{stall: sid, by: ^uid1, criers: 1, left_ms: 120_000}
      assert sid == st["id"]
      assert_push "w:cry_paid", %{coins: 4}
      assert Economy.balance(uid1, "coins") == before + 4

      push(s1, "w:cry", %{"stall" => st["id"]})
      assert_push "w:cry_refused", %{reason: "too_soon"}

      stand(s2, st["holder_at"])
      push(s2, "w:cry", %{"stall" => st["id"]})
      assert_broadcast "w:cried", %{by: ^uid2, criers: 2}
      # (both sockets report to this test: that's the second player's own thanks)
      assert_push "w:cry_paid", %{coins: 4}

      Process.sleep(2600)
      push(s1, "w:cry", %{"stall" => st["id"]})
      assert_broadcast "w:cried", %{by: ^uid1, criers: 2}
      refute_push "w:cry_paid", _
      assert Economy.balance(uid1, "coins") == before + 4

      push(s1, "w:cry", %{"stall" => "nope"})
      assert_push "w:cry_refused", %{reason: "no_stall"}

      # a newcomer is told who's gathered where
      _s3 = join_world("bz-cry-3", w)
      assert_push "w:crowds", %{crowds: [%{stall: ^sid, criers: 2}]}
      _ = uid2
    end

    test "a shop with nobody in it isn't called out for" do
      day = 20_794 * 86_400_000
      gone = Enum.find(0..86_399//5, &Server.KeeperRounds.out?(core(), "tea", day + &1 * 1000))
      at_ms(day + gone * 1000)
      w = seed_copy()
      s1 = join_world("bz-cry-out", w)
      tea = Enum.find(core()["bazaar"]["stalls"], &(&1["id"] == "tea"))
      stand(s1, tea["holder_at"])
      push(s1, "w:cry", %{"stall" => "tea"})
      assert_push "w:cry_refused", %{reason: "keeper_out"}
    end

    test "the pedlar: on her day, her curios for coins, one each, ledgered; gone on other days" do
      seed_items(["bazaar"])
      p = core()["bazaar"]["pedlar"]
      today = Server.DayClock.today()
      on = Enum.find(today..(today + 8), &(Bazaar.pedlar_road(&1, p) >= 0))
      off = Enum.find(today..(today + 8), &(Bazaar.pedlar_road(&1, p) < 0))
      shift_to = fn day -> at_ms(day * 86_400_000 + 3_600_000) end
      shift_to.(on)
      stock = Bazaar.pedlar_stock(on, p)
      assert length(stock) == 3

      w = seed_copy()
      s1 = join_world("bz-pedlar-1", w)
      assert_push "welcome", %{id: uid}
      push(s1, "w:pedlar_open", %{})
      assert_push "w:pedlar_stock", %{here: true, items: items, balance: bal0}
      assert Enum.map(items, & &1.key) == stock
      assert Enum.all?(items, &(&1.price >= 8 and &1.price <= 18 and &1.owned == false))

      [k1, k2 | _] = stock
      price = p["prices"][k1]
      # from another terrace: walk up to her
      stand(s1, [0, -420])
      push(s1, "w:pedlar_buy", %{"key" => k1})
      assert_push "w:pedlar_refused", %{reason: "away"}
      stand(s1, p["at"])
      Process.sleep(650)
      # short of coins: nothing moves
      if bal0 < price do
        push(s1, "w:pedlar_buy", %{"key" => k1})
        assert_push "w:pedlar_refused", %{reason: "coins"}
        Process.sleep(650)
      end

      {:ok, _} = Economy.grant_currency(uid, "coins", 40)
      before = Economy.balance(uid, "coins")
      push(s1, "w:pedlar_buy", %{"key" => k1})
      assert_push "w:pedlar_sold", %{key: ^k1, coins: ^price, balance: bal}
      assert bal == before - price and Economy.balance(uid, "coins") == bal
      assert_push "inventory", %{items: [_ | _]}
      id1 = Enum.find(Server.WorldItems.from_core(core()), &(&1.key == k1)).id
      assert Economy.owned_quantity(uid, id1) == 1
      # paced
      push(s1, "w:pedlar_buy", %{"key" => k2})
      assert_push "w:pedlar_refused", %{reason: "too_soon"}

      # one each
      Process.sleep(650)
      push(s1, "w:pedlar_buy", %{"key" => k1})
      assert_push "w:pedlar_refused", %{reason: "have"}
      # not on today's barrow
      Process.sleep(650)
      other = Enum.find(Map.keys(p["prices"]), &(&1 not in stock))
      push(s1, "w:pedlar_buy", %{"key" => other})
      assert_push "w:pedlar_refused", %{reason: "no_such"}

      Process.sleep(450)
      push(s1, "w:pedlar_open", %{})
      assert_push "w:pedlar_stock", %{here: true, items: items2}
      assert Enum.find(items2, &(&1.key == k1)).owned

      # another day: she's gone on
      shift_to.(off)
      Process.sleep(650)
      push(s1, "w:pedlar_buy", %{"key" => k2})
      assert_push "w:pedlar_refused", %{reason: "gone"}
      push(s1, "w:pedlar_open", %{})
      assert_push "w:pedlar_stock", %{here: false, items: []}
    end

    test "the pitches: set out what you've brought, one each, held under your name; nothing taken" do
      w = seed_copy()
      s1 = join_world("bz-pitch-1", w)
      assert_push "welcome", %{id: uid1}
      assert_push "w:pitches", %{pitches: []}
      s2 = join_world("bz-pitch-2", w)
      assert_push "welcome", %{id: uid2}
      [p0, p1] = [a_pitch(0), a_pitch(1)]

      stand(s1, p0["at"])
      push(s1, "w:pitch_set", %{"stall" => p0["id"]})
      assert_push "w:pitch_refused", %{reason: "nothing"}

      {:ok, _} = Economy.grant_stack(uid1, 1182, 2)
      {:ok, _} = Economy.grant_stack(uid1, 1061, 1)
      Process.sleep(850)
      push(s1, "w:pitch_set", %{"stall" => p0["id"]})
      assert_broadcast "w:pitch", %{stall: id0, by: ^uid1, items: items, left_ms: 900_000}
      assert id0 == p0["id"]
      assert Enum.map(items, & &1.key) |> Enum.sort() == ["dh_pinecone", "lf_cut_moth"]
      assert Economy.owned_quantity(uid1, 1182) == 2

      # somebody else can't take it while it's held
      {:ok, _} = Economy.grant_stack(uid2, 1061, 1)
      stand(s2, p0["at"])
      push(s2, "w:pitch_set", %{"stall" => p0["id"]})
      assert_push "w:pitch_refused", %{reason: "taken"}

      # one each: setting out at another pitch moves you
      stand(s1, p1["at"])
      Process.sleep(850)
      push(s1, "w:pitch_set", %{"stall" => p1["id"]})
      assert_broadcast "w:pitch", %{stall: ^id0, by: ""}
      assert_broadcast "w:pitch", %{by: ^uid1}

      _s3 = join_world("bz-pitch-3", w)
      assert_push "w:pitches", %{pitches: [%{by: ^uid1, items: [_, _]}]}

      # (two sockets joined from this test: every broadcast arrives twice, so match the one we mean)
      push(s1, "w:pitch_pack", %{"stall" => p1["id"]})
      id1 = p1["id"]
      assert_broadcast "w:pitch", %{stall: ^id1, by: ""}
      Process.sleep(50)
      assert Bazaar.pitches(w) == []
    end
  end
end

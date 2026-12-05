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

    test "the market itself is untouched: one fishmonger, one tinker, one carpenter, the dye shop" do
      props = core()["props"]
      assert Enum.count(props, &(&1["buys"] == "fish")) == 1
      assert Enum.count(props, &(&1["crafts"] == true)) == 1
      assert Enum.count(props, &(&1["builds"] == "house")) == 1
      assert Enum.any?(props, &(&1["type"] == "shopkeeper"))
      ids = MapSet.new(Enum.map(core()["bazaar"]["stalls"], & &1["id"]))
      for p <- props, p["type"] in ~w(fish_stall tinker_stall carpenter_stall), do: refute(MapSet.member?(ids, p["id"]))
    end

    test "minded stalls each have goods, and the four empty ones are the pitches" do
      b = core()["bazaar"]
      assert length(b["stalls"]) >= 40
      for s <- b["stalls"], do: assert(Map.has_key?(b["goods"], s["goods"]), s["id"])
      assert length(b["pitches"]["stalls"]) == 4
      for p <- b["pitches"]["stalls"] do
        prop = Enum.find(core()["props"], &(&1["id"] == p["id"]))
        assert prop["label"] == "an empty pitch"
      end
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

  describe "the channel" do
    test "calling out: a crowd for everyone, bigger with two voices; thanked once a UTC day" do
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

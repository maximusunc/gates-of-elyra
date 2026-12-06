defmodule Server.EbbmereTest do
  @moduledoc """
  EBBMERE's living on the flats (docs/worlds/ebbmere.md): the committed seed's `ebbmere` block and none of the world
  kit's furniture, the hook's pure rules (held to the same vectors as the client's EbbAlmanac), then the channel on a
  copy of the real world with the shared clock shifted to chosen moments of the tide: build a castle (and see it refused
  on wet sand, or where one stands), launch a boat at high water (and not at low), and find something rare in a pool
  (paid once a day). Then MESSAGE BOTTLES: sent only on the ebb at the water's edge and only from the authored lists,
  found on a later tide at that tide's strandline spots, never from someone blocked either way, kept in the table (so
  a restart keeps them) and trimmed to the cap.
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, Friends, Lamps, Repo, Tide, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.{EbBottle, EbBottles, EbField, Ebbmere}

  @p 360_000

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "ebbmere" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ebb-#{System.unique_integer([:positive])}",
        name: "Ebbmere copy",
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

  defp stand(s, [x, y]), do: stand(s, x, y)

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  # Make the hook's clock read `phase` of the way through tide `cycle`.
  defp at_tide(cycle, phase) do
    target = cycle * @p + round(phase * @p)
    Application.put_env(:server, Ebbmere, shift_ms: target - System.system_time(:millisecond))
  end

  defp this_cycle, do: Integer.floor_div(System.system_time(:millisecond), @p)

  setup do
    Lamps.reset()
    WorldItems.seed(WorldItems.from_core(core()))
    on_exit(fn -> Application.delete_env(:server, Ebbmere) end)
    :ok
  end

  describe "the seed" do
    test "the flats are the tide's own: no fire, chimes, lamps, garden or finds; one item, the bottle" do
      c = core()
      for k <- ["pickups", "hangout"], do: refute(Map.has_key?(c, k), k)
      assert [%{id: 1080, key: "eb_bottle", category: "trinket", sell: nil, pickup: nil}] = WorldItems.from_core(c)
      b = c["ebbmere"]["bottles"]
      assert length(b["spots"]) == 10
      hi = c["tide"]["level_high"]
      assert Enum.all?(b["spots"], &(&1["elev"] > hi - 0.04 and &1["elev"] < hi - 0.015))
      assert Enum.map(b["slots"], &length(&1["phrases"])) == [6, 10, 8]
      assert length(b["doodles"]) == 6 and length(b["doodle_names"]) == 6
      assert b["coins"] in 1..5 and b["per_day"] in 1..3
      assert Lamps.lamp_types(c) == []
      e = c["ebbmere"]
      assert length(e["castles"]["spots"]) == 12
      elevs = Enum.map(e["castles"]["spots"], & &1["elev"])
      assert elevs == Enum.sort(elevs, :desc)
      assert length(e["pools"]["list"]) == 15
      assert e["pools"]["coins"] in 3..5
      assert e["boats"]["slip"]["elev"] > 0.6
      assert Server.WorldHook.for_core(c) == Ebbmere
    end
  end

  describe "the pure rules" do
    test "hash01 and pool_rare: the client's vectors" do
      assert_in_delta Ebbmere.hash01(0, 0, 0), 0.7247953778132796, 1.0e-12
      assert_in_delta Ebbmere.hash01(4_900_000, 3, 11), 0.8493152398150414, 1.0e-12
      assert_in_delta Ebbmere.hash01(12345, 7, 13), 0.5940203764475882, 1.0e-12
      assert_in_delta Ebbmere.hash01(-5, 2, 11), 0.03227620082907379, 1.0e-12

      assert Enum.map(0..14, &Ebbmere.pool_rare(4_900_000, &1, 0.2, 4)) ==
               [-1, -1, -1, -1, -1, 3, -1, -1, -1, -1, 1, -1, -1, 3, -1]
    end

    test "message bottles: the client's vectors" do
      assert Ebbmere.bottle_spots(4_900_000, 10, 3) == [0, 4, 7]
      assert Ebbmere.bottle_spots(4_900_001, 10, 3) == [1, 3, 9]
      assert Ebbmere.bottle_spots(-3, 10, 3) == [0, 2, 9]
      assert Ebbmere.bottle_spots(5, 2, 3) == [0, 1] and Ebbmere.bottle_spots(5, 0, 3) == []
      assert Ebbmere.ebbing?(0.2) and Ebbmere.ebbing?(0.45)
      refute Ebbmere.ebbing?(0.01) or Ebbmere.ebbing?(0.6) or Ebbmere.ebbing?(0.98)
      assert Ebbmere.at_waters_edge?(0.55, 0.54, 0.012, 0.04) and Ebbmere.at_waters_edge?(0.535, 0.54, 0.012, 0.04)
      refute Ebbmere.at_waters_edge?(0.6, 0.54, 0.012, 0.04) or Ebbmere.at_waters_edge?(0.5, 0.54, 0.012, 0.04)
      sizes = [6, 10, 8]
      assert Ebbmere.bottle_valid?([0, 9, 7], 5, sizes, 6) and Ebbmere.bottle_valid?([2.0, 3.0, 1.0], 0.0, sizes, 6)
      refute Ebbmere.bottle_valid?([0, 10, 7], 0, sizes, 6)
      refute Ebbmere.bottle_valid?([0, 1], 0, sizes, 6)
      refute Ebbmere.bottle_valid?([0, 1, -1], 0, sizes, 6)
      refute Ebbmere.bottle_valid?([0, 1.5, 1], 0, sizes, 6)
      refute Ebbmere.bottle_valid?(["hello", 1, 1], 0, sizes, 6)
      refute Ebbmere.bottle_valid?([0, 1, 1], 6, sizes, 6)
      refute Ebbmere.bottle_valid?("hi", 0, sizes, 6)
    end

    test "the seabed read on the server: the client's TideField.elev_at" do
      f = EbField.from_spec(core()["tide"]["field"])
      assert f.w == 225 and f.h == 163
      for {p, e} <- [
            {[-470, 300], 0.7027036957},
            {[0, 0], 0.3501869217},
            {[123.5, -456.25], 0.4320501435},
            {[-1790, 1290], 0.9908183813},
            {[800, 555], 0.7462930083}
          ],
          do: assert_in_delta(EbField.elev_at(f, p), e, 1.0e-6)

      assert EbField.from_spec(core()["tide"]["field"]) == f
      assert EbField.elev_at(nil, [0, 0]) == 1.0
    end

    test "wash_ms: how long until the rising water reaches the sand" do
      t = core()["tide"]
      assert Ebbmere.wash_ms(t, 0.80, 0) == nil
      assert Ebbmere.wash_ms(t, 0.60, 0) == 0
      assert_in_delta Ebbmere.wash_ms(t, 0.54, div(@p, 2)), 90_000, 5
      assert Ebbmere.wash_ms(t, 0.74, div(@p, 2)) > Ebbmere.wash_ms(t, 0.40, div(@p, 2))
      left = Ebbmere.wash_ms(t, 0.40, div(@p, 2))
      assert_in_delta Tide.level(t, div(@p, 2) + left), 0.40, 0.002
    end
  end

  describe "the channel" do
    test "a castle on the Building Sands, for everyone until the water reaches it" do
      w = seed_copy()
      s = join_world("ebb-c", w)
      assert_push "w:flats", %{castles: [], boats: []}
      assert_push "welcome", %{id: uid}
      spots = core()["ebbmere"]["castles"]["spots"]
      [x, y] = hd(spots)["at"]
      low = length(spots) - 1
      at_tide(this_cycle(), 0.5)

      push(s, "w:castle_build", %{"spot" => 0})
      assert_push "w:castle_refused", %{reason: "away"}
      stand(s, x, y + 10)
      push(s, "w:castle_build", %{"spot" => 0, "moat" => true})
      assert_broadcast "w:castle", %{spot: 0, left_ms: left, moat: true, by: ^uid}
      assert_push "w:castle", %{spot: 0}
      assert left > 100_000 and left < 200_000
      Process.sleep(520)
      push(s, "w:castle_build", %{"spot" => 0})
      assert_push "w:castle_refused", %{reason: "standing"}

      # at high water the low sand is under the sea
      at_tide(this_cycle(), 0.02)
      [lx, ly] = Enum.at(spots, low)["at"]
      Process.sleep(520)
      stand(s, lx, ly + 10)
      push(s, "w:castle_build", %{"spot" => low})
      assert_push "w:castle_refused", %{reason: "wet"}

      _s2 = join_world("ebb-c2", w)
      assert_push "w:flats", %{castles: [%{spot: 0, moat: true, left_ms: l2}]}
      assert l2 > 0 and l2 <= left
    end

    test "a boat at the slipway: only at high water, one a tide" do
      w = seed_copy()
      s = join_world("ebb-b", w)
      assert_push "welcome", %{id: uid}
      slip = core()["ebbmere"]["boats"]["slip"]["at"]
      stand(s, slip)
      at_tide(this_cycle(), 0.5)
      push(s, "w:boat_launch", %{})
      assert_push "w:boat_refused", %{reason: "low"}
      at_tide(this_cycle(), 0.97)
      push(s, "w:boat_launch", %{})
      assert_broadcast "w:boat", %{id: ^uid, at: at}
      assert_push "w:boat", %{}
      assert is_integer(at)
      Process.sleep(520)
      push(s, "w:boat_launch", %{})
      assert_push "w:boat_refused", %{reason: "already"}

      _s2 = join_world("ebb-b2", w)
      assert_push "w:flats", %{boats: [%{id: ^uid, at: at2}]}
      assert abs(at2 - at) < 2_000
    end

    test "something rare in a tide pool: a few coins, once a UTC day" do
      cfg = core()["ebbmere"]["pools"]
      n = length(cfg["rare"])
      chance = cfg["rare_chance"]

      {cycle, i} =
        Enum.find_value((this_cycle() + 3)..(this_cycle() + 60), fn c ->
          rare = Enum.find(0..14, &(Ebbmere.pool_rare(c, &1, chance, n) >= 0))
          plain = Enum.find(0..14, &(Ebbmere.pool_rare(c, &1, chance, n) < 0))
          if rare && plain, do: {c, rare}
        end)

      none = Enum.find(0..14, &(Ebbmere.pool_rare(cycle, &1, chance, n) < 0))
      at_tide(cycle, 0.5)

      w = seed_copy()
      s = join_world("ebb-p", w)
      assert_push "welcome", %{id: uid}
      before = Economy.balance(uid, "coins")

      stand(s, Enum.at(cfg["list"], none)["at"])
      push(s, "w:pool_look", %{"pool" => none})
      assert_push "w:pool_refused", %{reason: "none"}

      Process.sleep(520)
      stand(s, Enum.at(cfg["list"], i)["at"])
      push(s, "w:pool_look", %{"pool" => i})
      assert_push "w:pool_ok", %{pool: ^i, coins: coins, balance: bal, rare: rare}
      assert coins == cfg["coins"] and bal == before + coins and rare in cfg["rare"]
      Process.sleep(520)
      push(s, "w:pool_look", %{"pool" => i})
      assert_push "w:pool_refused", %{reason: "given"}

      # at high water every pool is the sea's
      at_tide(cycle + 1, 0.0)
      Process.sleep(520)
      push(s, "w:pool_look", %{"pool" => i})
      assert_push "w:pool_refused", %{reason: "covered"}
    end
  end

  describe "message bottles" do
    # A castle spot standing at `elev` is a handy place on the open flats: at the tide's quarter (level 0.54) the one at
    # 0.545 is the water's edge.
    defp edge_spot do
      core()["ebbmere"]["castles"]["spots"] |> Enum.min_by(&abs(&1["elev"] - 0.545))
    end

    defp bottles, do: core()["ebbmere"]["bottles"]

    defp give_bottles(uid, n), do: Economy.grant_stack(uid, 1080, n)

    defp live_cycle(from) do
      spots = bottles()["spots"]
      Enum.find(from..(from + 50), fn c -> Ebbmere.bottle_spots(c, length(spots), bottles()["per_tide"]) != [] end)
    end

    defp live_spot(cycle) do
      spots = bottles()["spots"]
      i = hd(Ebbmere.bottle_spots(cycle, length(spots), bottles()["per_tide"]))
      {i, Enum.at(spots, i)["at"]}
    end

    test "sent only on the ebb, at the water's edge, from the lists, with a bottle in the bag" do
      w = seed_copy()
      s = join_world("ebb-s1", w)
      assert_push "welcome", %{id: uid}
      edge = edge_spot()
      c = this_cycle()
      msg = %{"parts" => [1, 2, 3], "doodle" => 2}

      at_tide(c, 0.25)
      stand(s, edge["at"])
      push(s, "w:bottle_send", msg)
      assert_push "w:bottle_refused", %{reason: "none"}

      give_bottles(uid, 1)
      Process.sleep(520)
      push(s, "w:bottle_send", %{"parts" => [1, 2, 99], "doodle" => 2})
      assert_push "w:bottle_refused", %{reason: "bad"}
      Process.sleep(520)
      push(s, "w:bottle_send", %{"parts" => ["Hello there", 2, 3], "doodle" => 2})
      assert_push "w:bottle_refused", %{reason: "bad"}

      Process.sleep(520)
      at_tide(c, 0.7)
      push(s, "w:bottle_send", msg)
      assert_push "w:bottle_refused", %{reason: "flood"}

      Process.sleep(520)
      at_tide(c, 0.25)
      [x, y] = edge["at"]
      stand(s, x, y + 400)
      push(s, "w:bottle_send", msg)
      assert_push "w:bottle_refused", %{reason: "edge"}

      Process.sleep(520)
      stand(s, edge["at"])
      push(s, "w:bottle_send", msg)
      assert_broadcast "w:bottle_sent", %{by: ^uid, at: [_, _]}
      assert_push "w:bottle_sent", %{}
      assert Economy.owned_quantity(uid, 1080) == 0
      assert [%EbBottle{parts: [1, 2, 3], doodle: 2, sent_cycle: ^c}] = Repo.all(EbBottle)
    end

    test "found on a later tide, by someone else; never your own, never across a block; news for the sender" do
      w = seed_copy()
      a = join_world("ebb-a", w)
      assert_push "welcome", %{id: ua}
      give_bottles(ua, 2)
      c = this_cycle()
      at_tide(c, 0.25)
      stand(a, edge_spot()["at"])
      push(a, "w:bottle_send", %{"parts" => [0, 6, 3], "doodle" => 5})
      assert_push "w:bottle_sent", %{by: ^ua}

      # the same tide: it hasn't been out a high water yet
      c1 = live_cycle(c + 1)
      {i, at} = live_spot(c1)
      b = join_world("ebb-b", w)
      assert_push "welcome", %{id: ub}
      Friends.block(ub, ua)
      cblock = join_world("ebb-c", w)
      assert_push "welcome", %{id: uc}

      # the blocker finds an empty bottle, never the message
      at_tide(c1, 0.3)
      stand(b, at)
      push(b, "w:bottle_take", %{"spot" => i})
      assert_push "w:bottle_found", %{spot: ^i, message: nil, kept: true, coins: 0}
      assert Economy.owned_quantity(ub, 1080) == 1
      Process.sleep(520)
      push(b, "w:bottle_take", %{"spot" => i})
      assert_push "w:bottle_refused", %{reason: "had"}

      # the sender never finds their own
      Process.sleep(520)
      stand(a, at)
      push(a, "w:bottle_take", %{"spot" => i})
      assert_push "w:bottle_found", %{message: nil}

      # somebody else does: the message, a few coins (once a day), and the bottle to keep
      before = Economy.balance(uc, "coins")
      stand(cblock, at)
      push(cblock, "w:bottle_take", %{"spot" => i})
      coins = bottles()["coins"]
      assert_push "w:bottle_found", %{message: %{parts: [0, 6, 3], doodle: 5, name: name}, kept: true, coins: ^coins, balance: bal}
      assert is_binary(name) and name != "" and bal == before + coins
      assert [%EbBottle{found_by: ^uc}] = Repo.all(EbBottle)

      # the sender hears on coming back, once
      _a2 = join_world("ebb-a", w)
      assert_push "w:bottle_news", %{names: [finder]}
      assert is_binary(finder)
      _a3 = join_world("ebb-a", w)
      refute_push "w:bottle_news", _, 300
    end

    test "only where this tide left one, while the water is off it, and walking up to it" do
      w = seed_copy()
      s = join_world("ebb-t", w)
      assert_push "welcome", %{id: _uid}
      spots = bottles()["spots"]
      c = live_cycle(this_cycle() + 2)
      live = Ebbmere.bottle_spots(c, length(spots), bottles()["per_tide"])
      dead = Enum.find(0..(length(spots) - 1), &(&1 not in live))
      {i, at} = live_spot(c)

      at_tide(c, 0.3)
      stand(s, Enum.at(spots, dead)["at"])
      push(s, "w:bottle_take", %{"spot" => dead})
      assert_push "w:bottle_refused", %{reason: "none"}
      Process.sleep(520)
      push(s, "w:bottle_take", %{"spot" => i})
      assert_push "w:bottle_refused", %{reason: "away"}
      Process.sleep(520)
      at_tide(c, 0.0)
      stand(s, at)
      push(s, "w:bottle_take", %{"spot" => i})
      assert_push "w:bottle_refused", %{reason: "covered"}
      Process.sleep(520)
      push(s, "w:bottle_take", %{"spot" => 99})
      assert_push "w:bottle_refused", %{reason: "no_spot"}
    end

    test "a full bag leaves an empty bottle where it lies" do
      w = seed_copy()
      s = join_world("ebb-f", w)
      assert_push "welcome", %{id: uid}
      give_bottles(uid, bottles()["max_held"])
      c = live_cycle(this_cycle() + 2)
      {i, at} = live_spot(c)
      at_tide(c, 0.3)
      stand(s, at)
      push(s, "w:bottle_take", %{"spot" => i})
      assert_push "w:bottle_refused", %{reason: "full"}
      assert Economy.owned_quantity(uid, 1080) == bottles()["max_held"]
    end

    test "the daily limit, how many are out at once, and the table's cap" do
      w = seed_copy()
      s = join_world("ebb-d", w)
      assert_push "welcome", %{id: uid}
      give_bottles(uid, 4)
      at_tide(this_cycle(), 0.25)
      stand(s, edge_spot()["at"])

      for _ <- 1..bottles()["per_day"] do
        push(s, "w:bottle_send", %{"parts" => [0, 0, 0], "doodle" => 0})
        assert_push "w:bottle_sent", %{}
        Process.sleep(520)
      end

      push(s, "w:bottle_send", %{"parts" => [0, 0, 0], "doodle" => 0})
      assert_push "w:bottle_refused", %{reason: "today"}

      # straight to the store: the cap keeps the newest
      {:ok, other} = Server.Accounts.resolve_token("ebb-d2")
      Economy.grant_stack(other.user_id, 1080, 5)

      opts = %{cycle: 1, now: 1, day: 1, per_day: 9, at_sea: 9, cap: 3, item_id: 1080}

      for k <- 1..3 do
        assert {:ok, _} = EbBottles.send(w, other.user_id, "Other", [k, 0, 0], 0, %{opts | now: k})
      end

      assert EbBottles.count(w) == 3
      assert Repo.all(EbBottle) |> Enum.map(& &1.parts) |> Enum.sort() == [[1, 0, 0], [2, 0, 0], [3, 0, 0]]
      assert {:error, :at_sea} = EbBottles.send(w, other.user_id, "Other", [4, 0, 0], 0, %{opts | at_sea: 3})
      assert Economy.owned_quantity(other.user_id, 1080) == 2
    end
  end
end

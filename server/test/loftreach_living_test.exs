defmodule Server.LoftreachLivingTest do
  @moduledoc """
  LOFTREACH's "living up there" (docs/worlds/loftreach.md), read from the committed seed: the world kit pieces its spec
  switches on (the kite stakes as the kit's lamps, the lost kite as a kit daily find, the two hammocks over the drop),
  its own hook's pure rule (which island the high clouds draw over today), then the channel on a copy of the real
  world: the tuft of cloudwool on today's island, only there, only standing by it, once a UTC day.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, DayClock, Economy, Hotbar, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.{Loftreach, LrKite}

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "loftreach" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "lr-#{System.unique_integer([:positive])}",
        name: "Loftreach copy",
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

  defp stand(s, {x, y}), do: stand(s, x, y)

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    :ok
  end

  describe "the seed" do
    test "Loftreach's own things, in its own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["lr_cloudwool", "lr_lost_kite", "lr_kite", "lr_paper_bird"]
      # your kite and paper birds are yours, not the fishmonger's
      assert Enum.all?(items, &(&1.key not in ["lr_kite", "lr_paper_bird"] or &1.sell == nil))
      assert Enum.all?(items, &(&1.id in 1220..1239))
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Loftreach
    end

    test "kites are the kit's lamps, the lost kite a daily find that turns up about one day in six" do
      h = core()["hangout"]
      assert h["lamps"]["type"] == "lr_kite_stake"
      assert Enum.count(core()["props"], &(&1["type"] == "lr_kite_stake")) == 6
      assert [lost] = DailyFinds.config(core())
      assert lost.key == "lr_lost_kite"
      assert lost.coins in 3..5
      days = Enum.count(20_000..20_599, fn d -> DailyFinds.today(lost, d) != [] end)
      assert days in 80..120
      refute Map.has_key?(h, "fire")
      refute Map.has_key?(h, "garden")
      refute Map.has_key?(h, "chimes")
    end

    test "two hammocks to lie in over the drop" do
      assert Enum.map(core()["seats"], & &1["id"]) == ["lr_kite_hammock", "lr_pasture_hammock"]
      assert Enum.all?(core()["seats"], &(&1["pose"] == "lie"))
      assert core()["loftreach"]["drop"]["seats"] == ["lr_kite_hammock", "lr_pasture_hammock"]
    end
  end

  describe "pure rules" do
    test "the cloud tuft is parsed like a kit find: one island a day, every island in turn" do
      find = Loftreach.cloud_find(core())
      assert find.key == "lr_cloudwool"
      assert length(find.spots) == 8
      assert find.coins == 3
      assert find.item == "lr_cloudwool"
      islands = for d <- 20_000..20_007, do: Loftreach.cloud_island(find, d)
      assert Enum.sort(islands) == Enum.to_list(0..7)
      assert Loftreach.cloud_island(nil, 20_000) == -1
      assert Loftreach.cloud_find(%{}) == nil
    end
  end

  describe "your own kite and paper birds: pure rules" do
    test "a look is one choice from each authored list, kept as 's.c.t' (the client's LrKite holds the same vectors)" do
      sizes = LrKite.sizes(core()["loftreach"]["own_kite"])
      assert sizes == [4, 6, 4]
      assert LrKite.encode([2, 5, 1]) == "2.5.1"
      assert LrKite.decode("2.5.1", sizes) == [2, 5, 1]
      assert LrKite.decode("0.0.0", sizes) == [0, 0, 0]
      assert LrKite.decode("3.5.3", sizes) == [3, 5, 3]

      for bad <- ["4.0.0", "0.6.0", "0.0.4", "-1.0.0", "1.2", "1.2.3.4", "a.b.c", "", "1..2"],
          do: assert(LrKite.decode(bad, sizes) == nil, bad)

      refute LrKite.valid?([1.5, 0, 0], sizes)
      refute LrKite.valid?(["1", 0, 0], sizes)
      assert LrKite.encode([1, 2]) == ""
      assert LrKite.decode(nil, sizes) == nil
    end

    test "today's paper: every colour in turn, the same as the client's" do
      papers = for d <- 20_000..20_004, do: LrKite.paper_today(d, 5, 1223)
      assert Enum.sort(papers) == [0, 1, 2, 3, 4]
      assert papers == [3, 0, 1, 2, 4]
      assert LrKite.paper_today(20_000, 0, 1) == -1
    end

    test "the seed: a table on Kite Green, a kite for a few coins, at most three birds in hand" do
      k = core()["loftreach"]["own_kite"]
      b = core()["loftreach"]["paper_bird"]
      assert k["cost"] in 1..8
      assert b["max_held"] == 3
      assert k["table"] == "lr_kite_table" and b["table"] == "lr_kite_table"
      assert Enum.count(core()["props"], &(&1["id"] == "lr_kite_table")) == 1
    end
  end

  describe "the channel" do
    test "the tuft: only on today's island, only standing by it, once a day" do
      w = seed_copy()
      s = join_world("lr-cloud-1", w)
      assert_push("welcome", %{id: uid})
      find = Loftreach.cloud_find(core())
      today = Loftreach.cloud_island(find, DayClock.today())
      other = rem(today + 1, 8)
      at = Enum.at(find.spots, today)

      # another island: refused
      stand(s, Enum.at(find.spots, other))
      push(s, "w:cloud_gift", %{"spot" => other})
      assert_push("w:cloud_gift_refused", %{reason: "not_today"})
      Process.sleep(1_050)

      # today's, from a long way off
      stand(s, 0, 0)
      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_refused", %{reason: "away"})

      # too soon after the last
      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_refused", %{reason: "too_soon"})
      Process.sleep(1_050)

      before = Economy.balance(uid, "coins")
      stand(s, at)
      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_ok", %{coins: 3, item: "lr_cloudwool", balance: bal})
      assert bal == before + 3
      assert_push("inventory", %{items: [_ | _]})
      assert Economy.owned_quantity(uid, 1220) == 1
      Process.sleep(1_050)

      push(s, "w:cloud_gift", %{"spot" => today})
      assert_push("w:cloud_gift_refused", %{reason: "given"})
      assert Economy.balance(uid, "coins") == before + 3

      # nonsense is refused, not crashed on
      Process.sleep(1_050)
      push(s, "w:cloud_gift", %{"spot" => 99})
      assert_push("w:cloud_gift_refused", %{reason: "no_find"})
      push(s, "w:cloud_gift", %{"spot" => "x"})
      refute_push("w:cloud_gift_ok", _, 200)
    end

    defp table, do: Enum.find(core()["props"], &(&1["id"] == "lr_kite_table"))["position"] |> List.to_tuple()

    test "your own kite: made at the table for a few coins, once; re-dressed free; flown for everyone in its look" do
      w = seed_copy()
      s = join_world("lr-kite-1", w)
      assert_push("welcome", %{id: uid})
      assert_push("w:kites_up", %{kites: [], mine: nil})
      kite = 1222

      # flying before you have one
      push(s, "w:kite_fly", %{"on" => true})
      assert_push("w:kite_refused", %{reason: "no_kite"})

      # away from the table
      stand(s, 0, 0)
      push(s, "w:kite_make", %{"look" => [1, 2, 3]})
      assert_push("w:kite_refused", %{reason: "away"})
      Process.sleep(650)

      # at the table, but nothing in your pocket (a newcomer's starting coins spent)
      {:ok, 0} = Economy.sink_currency(uid, "coins", Economy.balance(uid, "coins"))
      stand(s, table())
      push(s, "w:kite_make", %{"look" => [1, 2, 3]})
      assert_push("w:kite_refused", %{reason: "coins"})
      assert Economy.owned_quantity(uid, kite) == 0
      Process.sleep(650)

      # not a look: refused, nothing taken
      {:ok, _} = Economy.grant_currency(uid, "coins", 12)
      push(s, "w:kite_make", %{"look" => [9, 0, 0]})
      assert_push("w:kite_refused", %{reason: "bad"})
      push(s, "w:kite_make", %{"look" => "1.2.3"})
      refute_push("w:kite_made", _, 200)
      Process.sleep(650)

      push(s, "w:kite_make", %{"look" => [1, 2, 3]})
      assert_push("w:kite_made", %{look: "1.2.3", made: true, coins: 5, balance: 7})
      assert_push("inventory", %{items: [_ | _]})
      assert_push("hotbar", %{slots: [^kite | _]})
      assert Economy.balance(uid, "coins") == 7
      assert Economy.owned_quantity(uid, kite) == 1
      assert LrKite.look(uid, kite) == "1.2.3"
      Process.sleep(650)

      # re-dressed: free, still one kite
      push(s, "w:kite_make", %{"look" => [3, 0, 2]})
      assert_push("w:kite_made", %{look: "3.0.2", made: false, coins: 0, balance: 7})
      assert Economy.owned_quantity(uid, kite) == 1
      assert LrKite.look(uid, kite) == "3.0.2"

      # flown: everyone is told, in the look on the item
      s2 = join_world("lr-kite-2", w)
      push(s, "w:kite_fly", %{"on" => true})
      assert_broadcast("w:kite_flying", %{by: ^uid, look: "3.0.2"})
      assert_push("w:kite_flying", %{by: ^uid})
      assert [%{by: ^uid, look: "3.0.2"}] = LrKite.fliers(w)

      # a newcomer is told who is flying what
      _s3 = join_world("lr-kite-3", w)
      assert_push("w:kites_up", %{kites: [%{by: ^uid, look: "3.0.2"}]})

      # re-dressed in the air: everyone sees the new look
      Process.sleep(650)
      push(s, "w:kite_make", %{"look" => [0, 4, 1]})
      assert_broadcast("w:kite_flying", %{by: ^uid, look: "0.4.1"})
      assert [%{look: "0.4.1"}] = LrKite.fliers(w)

      # reeled in
      push(s, "w:kite_fly", %{"on" => false})
      assert_broadcast("w:kite_landed", %{by: ^uid})
      assert LrKite.fliers(w) == []

      # back in the world later: your kite remembered, nothing left flying
      Process.sleep(650)
      push(s, "w:kite_fly", %{"on" => true})
      Process.sleep(150)
      assert [%{by: ^uid}] = LrKite.fliers(w)
      ctx = %{user_id: uid, world_id: w, core: core(), state: %{}, now: 0, pos: nil, name: "x"}
      assert [{:push, "kites_up", %{kites: [], mine: "0.4.1"}}] = Loftreach.join(ctx)
      assert LrKite.fliers(w) == []
      leave(s2)
    end

    test "a paper bird: folded free at the table, three at most, let go for everyone to watch, and gone" do
      w = seed_copy()
      s = join_world("lr-bird-1", w)
      assert_push("welcome", %{id: uid})
      bird = 1223

      push(s, "w:bird_release", %{})
      assert_push("w:bird_refused", %{reason: "none"})

      stand(s, 0, 0)
      push(s, "w:bird_fold", %{})
      assert_push("w:bird_refused", %{reason: "away"})
      Process.sleep(850)

      before = Economy.balance(uid, "coins")
      stand(s, table())
      paper = LrKite.paper_today(DayClock.today(), 5, 1223)

      for n <- 1..3 do
        push(s, "w:bird_fold", %{})
        assert_push("w:bird_folded", %{held: ^n, paper: ^paper})
        Process.sleep(850)
      end

      assert bird in Hotbar.slots(uid)
      push(s, "w:bird_fold", %{})
      assert_push("w:bird_refused", %{reason: "full"})
      assert Economy.owned_quantity(uid, bird) == 3
      assert Economy.balance(uid, "coins") == before

      # let go: everyone sees it, from where you stand
      {x, y} = table()
      push(s, "w:bird_release", %{})
      assert_broadcast("w:bird_flown", %{by: ^uid, at: [ax, ay], seed: seed, paper: ^paper, t: t})
      assert round(ax) == x and round(ay) == y
      assert is_integer(seed) and is_integer(t)
      assert Economy.owned_quantity(uid, bird) == 2

      # too soon after the last
      push(s, "w:bird_release", %{})
      assert_push("w:bird_refused", %{reason: "too_soon"})

      for _ <- 1..2 do
        Process.sleep(1_250)
        push(s, "w:bird_release", %{})
        assert_broadcast("w:bird_flown", %{by: ^uid})
      end

      assert Economy.owned_quantity(uid, bird) == 0
      assert_push("hotbar", %{slots: [nil | _] = slots})
      refute bird in slots
      Process.sleep(1_250)
      push(s, "w:bird_release", %{})
      assert_push("w:bird_refused", %{reason: "none"})
    end
  end
end

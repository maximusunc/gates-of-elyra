defmodule Server.BobbledownTest do
  @moduledoc """
  LIVING IN BOBBLEDOWN (docs/worlds/bobbledown.md): the committed seed read by the server's own rules, and the world's
  own hook. Only one item of its own (rock sugar), no kit furniture (no pickups, lamps or bed), the rock sugar only on a
  sugar-rain day, and the Burbler's breathing: where each breath comes down (the client's BurblerBreath's twin, held to
  the same vectors) and the once-a-day pay for popping the newest, judged by the server's own clock and position.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, DayClock, Economy, Lamps, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Bobbledown
  alias Server.Worlds.Bobbledown.Breath

  setup_all do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {_s, c} -> c["world_id"] == "bobbledown" end)
    %{core: core}
  end

  describe "the seed" do
    test "one item of its own, in its own id range, and no kit furniture", %{core: core} do
      items = WorldItems.from_core(core)
      assert Enum.map(items, & &1.key) == ["bd_rock_sugar"]
      assert Enum.all?(items, &(&1.id in 1000..1019))
      assert WorldItems.pickup_items(core) == %{}
      assert Map.get(core, "pickups", []) == []
      assert Lamps.lamp_types(core) == []
      assert Server.Garden.bed(core) == nil
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
    end

    test "rock sugar only on a sugar-rain day", %{core: core} do
      [sugar] = DailyFinds.config(core)
      assert sugar.key == "rock_sugar" and sugar.coins == 4 and sugar.item == "bd_rock_sugar"
      days = 20_400..20_579
      sugar_days = Enum.filter(days, &(DailyFinds.today(sugar, &1) != []))
      assert length(sugar_days) in 12..30
      assert Enum.all?(sugar_days, &(length(DailyFinds.today(sugar, &1)) == 3))
      day = hd(sugar_days)
      [spot | _] = DailyFinds.today(sugar, day)
      {x, y} = Enum.at(sugar.spots, spot)
      assert DailyFinds.judge(sugar, spot, day, [x, y]) == :ok
      off = Enum.find(days, &(DailyFinds.today(sugar, &1) == []))
      assert DailyFinds.judge(sugar, spot, off, [x, y]) == {:error, "not_today"}
      assert DayClock.pick(day, length(sugar.spots), sugar.rule) == DailyFinds.today(sugar, day)
    end

    test "the Burbler's breath spots are flare props (a pop is relayed)", %{core: core} do
      cfg = Breath.config(core)
      assert cfg.n == 12 and cfg.period_ms == 240_000 and cfg.land_ms == 162_000 and cfg.coins == 3
      ids = core["bobbledown"]["breath"]["spots"]
      props = Map.new(core["props"], &{&1["id"], &1})
      assert Enum.all?(ids, &(props[&1]["flare"] == true))
    end
  end

  describe "the Burbler's breathing" do
    defp twelve, do: Breath.config(%{"bobbledown" => %{"breath" => %{"positions" => for(i <- 0..11, do: [i * 100, 1000]), "salt" => 23}}})

    test "where each breath comes down: the client's vectors" do
      cfg = twelve()
      # The same vectors as gates-of-elyra/tests/test_bobbledown.gd (BurblerBreath): keep them equal.
      want = %{0 => 10, 1 => 3, 2 => 6, 7 => 9, 100 => 0, 7_333_333 => 3, 7_333_334 => 10, -3 => 1}
      assert Map.new(want, fn {k, _} -> {k, Breath.spot(cfg, k)} end) == want
      assert Breath.landed_at(cfg, 1_764_000_000_000) == 7_349_999
      assert Breath.landed_at(cfg, 1_764_000_161_999) == 7_349_999
      assert Breath.landed_at(cfg, 1_764_000_162_000) == 7_350_000
      assert Breath.landed_at(cfg, 1_764_000_400_000) == 7_350_000
      assert Enum.all?(1000..1400, &(Breath.spot(cfg, &1) != Breath.spot(cfg, &1 - 1)))
      assert Breath.config(%{}) == nil
    end

    test "judged by where you stand" do
      cfg = twelve()
      t = 7_350_000 * 240_000 + 162_000 + 1000
      {x, y} = Breath.spot_pos(cfg, 7_350_000)
      assert Breath.judge(cfg, t, [x + 30, y]) == {:ok, 7_350_000}
      assert Breath.judge(cfg, t, [x + 300, y]) == {:error, "away"}
      assert Breath.judge(cfg, t, nil) == {:error, "away"}
      {px, py} = Breath.spot_pos(cfg, 7_349_999)
      assert Breath.judge(cfg, t, [px, py]) == {:ok, 7_349_999}
      assert Breath.judge(cfg, t + 30_000, [px, py]) == {:error, "away"}
      refute Bobbledown.correlation("u", "w", 20_000) == Bobbledown.correlation("u", "w", 20_001)
      assert Bobbledown.correlation("u", "w", 20_000) == Bobbledown.correlation("u", "w", 20_000)
    end
  end

  describe "the hook" do
    defp seed_world(core) do
      world_id = Ecto.UUID.generate()

      {:ok, _} =
        Worlds.upsert(%{
          world_id: world_id,
          slug: "bd-#{System.unique_integer([:positive])}",
          name: "Bobbledown test",
          display_types: ["2d"],
          version: 1,
          spec: %{"core" => core, "profiles" => %{"2d" => %{}}}
        })

      world_id
    end

    test "pop the newest breath: paid once a UTC day, standing by it", %{core: core} do
      assert Server.WorldHook.for_core(core) == Bobbledown
      w = seed_world(core)
      {:ok, socket} = connect(UserSocket, %{"token" => "bd-breath-1"})
      {:ok, _reply, s} = subscribe_and_join(socket, "world:" <> w, %{})
      assert_push "welcome", %{id: uid}

      push(s, "w:pop_breath", %{})
      assert_push "w:breath_refused", %{reason: "away"}

      cfg = Breath.config(core)
      # stand by the newest (both it and the one before, if it has only just come down)
      {x, y} = Breath.spot_pos(cfg, Breath.landed_at(cfg, System.system_time(:millisecond)))
      push(s, "state", %{"p" => [x + 10, y], "pf" => [0, 1], "c" => [x + 25, y], "cl" => [0, 1]})
      Process.sleep(1600)
      before = Economy.balance(uid, "coins")
      push(s, "w:pop_breath", %{})
      assert_push "w:breath_ok", %{coins: 3, balance: balance}
      assert balance == before + 3
      push(s, "w:pop_breath", %{})
      assert_push "w:breath_refused", %{reason: "too_soon"}
      Process.sleep(1600)
      push(s, "w:pop_breath", %{})
      assert_push "w:breath_refused", %{reason: "given"}
      assert Economy.balance(uid, "coins") == before + 3
    end
  end
end

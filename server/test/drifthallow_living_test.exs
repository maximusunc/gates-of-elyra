defmodule Server.DrifthallowLivingTest do
  @moduledoc """
  LIVING IN DRIFTHALLOW (docs/worlds/drifthallow.md), read from the committed seed: the world's own items, the Lying
  Field's seats, the five night creatures' lines and the hook's choice of today's (held to the client's vectors,
  tests/test_dh_snow.gd), then the channel on a copy of the real world: take what today's creature left, standing at
  the end of its line, once a day; another night's line is refused. Then the owner's three yeses: the snowmen (rules held
  to the client's vectors, tests/test_dh_snowman.gd; built step by step on the channel, seen by everyone, paid once a
  day) and ice fishing (only at the holes, with the world's own catches).
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, DayClock, Economy, Fishing, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.{DhSnowman, Drifthallow}

  # [day, today's line among five], shared with the client's TestDhSnow.TRAIL_DAYS
  @trail_days [[0, 2], [1, 4], [2, 3], [20786, 3], [20787, 2], [20788, 0], [20789, 1], [20790, 2]]
  @rule %{"mode" => "shuffle", "per_day" => 1, "salt" => 61}

  # [steps, left_ms, life_ms(steps), slump(left) * 1000 rounded, action], shared with TestDhSnowman.SNOWMAN_VECTORS
  @snow_cfg %{"idle_s" => 600, "stand_s" => 1500, "fade_s" => 240}
  @snowman_vectors [
    [0, 0, 0, 1000, "step"],
    [1, 500_000, 600_000, 0, "step"],
    [3, 120_000, 600_000, 500, "step"],
    [4, 0, 600_000, 1000, "step"],
    [5, 1_000_000, 1_500_000, 0, "none"],
    [5, 240_000, 1_500_000, 0, "none"],
    [5, 239_000, 1_500_000, 4, "pat"],
    [5, 60_000, 1_500_000, 750, "pat"],
    [5, 0, 1_500_000, 1000, "step"]
  ]

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "drifthallow" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "dh-#{System.unique_integer([:positive])}",
        name: "Drifthallow copy",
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
    test "the snow's own things, in Drifthallow's own range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) ==
               ["dh_owl_feather", "dh_pinecone", "dh_hare_tuft", "dh_birch_curl", "dh_rosehips", "dh_glass_char", "dh_starfin"]

      assert Enum.find(items, &(&1.key == "dh_glass_char")).category == "fish"
      assert Enum.find(items, &(&1.key == "dh_starfin")).category == "rare_fish"
      assert Enum.all?(items, &(&1.id in 1060..1079))
    end

    test "the hook is found by the world's name; no kit fire, chimes, lamps, bed or daily find" do
      assert Server.WorldHook.for_core(core()) == Drifthallow
      assert DailyFinds.config(core()) == []
      assert core()["hangout"] == nil
    end

    test "the Lying Field: five places to lie back in the snow; a stool by each of the four holes" do
      {angels, stools} = Enum.split_with(core()["seats"], &String.starts_with?(&1["id"], "dh_angel_"))
      assert length(angels) == 5 and Enum.all?(angels, &(&1["pose"] == "lie"))
      assert length(stools) == 4 and Enum.all?(stools, &String.starts_with?(&1["id"], "dh_hole_stool_"))
    end

    test "a snowman's life, slump and what a touch does: the same as the client's" do
      for [k, left, life, slump, action] <- @snowman_vectors do
        assert DhSnowman.life_ms(k, @snow_cfg) == life
        assert round(DhSnowman.slump(left, @snow_cfg) * 1000) == slump
        assert DhSnowman.action(k, left, @snow_cfg) == action
      end
    end

    test "ice fishing: only at the holes (a stool is close enough), the world's own fish among the old ones" do
      c = core()
      catches = Fishing.catches_for(c)
      keys = Enum.map(catches, & &1.key)
      assert "dh_glass_char" in keys and "dh_starfin" in keys and "minnow" in keys and "koi" not in keys
      starfin = Enum.find(catches, &(&1.key == "dh_starfin"))
      assert starfin.kind == "rare_fish" and starfin.sell == nil

      for [hx, hy] <- c["fishing"]["holes"], do: assert(Fishing.at_hole?(c, [hx - 24, hy]))
      refute Fishing.at_hole?(c, [-40, 230])
      refute Fishing.at_hole?(c, c["player_spawn"])
    end

    test "five night creatures, each with its own find" do
      cfg = Drifthallow.config(core())
      assert Enum.map(cfg.trails, & &1.key) == ["hare", "squirrel", "owl", "deer", "stoat"]
      assert Enum.all?(cfg.trails, &(&1.end != nil and is_binary(&1.item)))
      assert cfg.rule == @rule and cfg.coins == 3
    end

    test "today's line: the same choice as the client's" do
      for [day, want] <- @trail_days, do: assert(Drifthallow.today_trail(day, 5, @rule) == want)
      assert Drifthallow.today_trail(3, 0, @rule) == nil
    end
  end

  describe "the channel" do
    test "take what today's creature left: at the end of its line, once a day; another night's is refused" do
      w = seed_copy()
      s = join_world("dh-tracks-1", w)
      assert_push "welcome", %{id: uid}
      cfg = Drifthallow.config(core())
      i = Drifthallow.today_trail(DayClock.day_of(System.os_time(:millisecond)), 5, cfg.rule)
      trail = Enum.at(cfg.trails, i)
      other = rem(i + 1, 5)

      stand(s, Enum.at(cfg.trails, other).end)
      push(s, "w:track_find", %{"trail" => other})
      assert_push "w:track_find_refused", %{reason: "not_today"}
      Process.sleep(1_100)

      stand(s, 0, 900)
      push(s, "w:track_find", %{"trail" => i})
      assert_push "w:track_find_refused", %{reason: "away"}
      Process.sleep(1_100)

      before = Economy.balance(uid, "coins")
      stand(s, trail.end)
      push(s, "w:track_find", %{"trail" => i})
      assert_push "w:track_find_ok", %{coins: 3, item: item, count: 1, balance: bal, trail: ^i}
      assert item == trail.item and bal == before + 3
      assert_push "inventory", %{items: [_ | _]}
      assert Economy.owned_quantity(uid, WorldItems.ids([item])[item]) == 1

      push(s, "w:track_find", %{"trail" => i})
      assert_push "w:track_find_refused", %{reason: "too_soon"}
      Process.sleep(1_100)
      push(s, "w:track_find", %{"trail" => i})
      assert_push "w:track_find_refused", %{reason: "given"}

      push(s, "w:track_find", %{"trail" => 99})
      assert_push "w:track_find_refused", %{reason: "no_trail"}
    end

    test "a snowman: rolled up step by step by two, seen by both, finished with a topper, paid once a day" do
      w = seed_copy()
      a = join_world("dh-snow-a-#{System.unique_integer([:positive])}", w)
      assert_push "welcome", %{id: ua}
      assert_push "w:snowmen", %{snowmen: [%{spot: 0, steps: 0, left_ms: 0} | _]}
      b = join_world("dh-snow-b-#{System.unique_integer([:positive])}", w)
      assert_push "welcome", %{id: ub}
      at = Enum.at(Drifthallow.snow_cfg(core())["spots"], 0)["at"]

      stand(a, 0, 0)
      push(a, "w:snowman", %{"spot" => 0})
      assert_push "w:snowman_refused", %{spot: 0, reason: "away"}
      Process.sleep(2_600)

      stand(a, at)
      stand(b, at)
      push(a, "w:snowman", %{"spot" => 0})
      assert_push "w:snowman", %{spot: 0, kind: "step", by: ^ua, snowmen: [%{steps: 1} | _]}
      assert_push "w:snowman", %{spot: 0, kind: "step"}
      push(a, "w:snowman", %{"spot" => 0})
      assert_push "w:snowman_refused", %{reason: "too_soon"}

      for {s, n} <- [{b, 2}, {a, 3}, {b, 4}] do
        Process.sleep(if s == a, do: 2_600, else: 50)
        push(s, "w:snowman", %{"spot" => 0})
        assert_push "w:snowman", %{snowmen: [%{steps: ^n} | _]}
        assert_push "w:snowman", %{snowmen: [%{steps: ^n} | _]}
      end

      before = Economy.balance(ub, "coins")
      Process.sleep(2_600)
      push(b, "w:snowman", %{"spot" => 0, "form" => "fox"})
      assert_push "w:snowman", %{snowmen: [%{steps: 5, topper: "fox"} | _], by: ^ub}
      assert_push "w:snowman", %{snowmen: [%{steps: 5} | _]}
      assert_push "w:snowman_paid", %{coins: 3, spot: 0}
      assert Economy.balance(ub, "coins") == before + 3

      # the other helper asks and is paid; the finisher asking again is paid nothing more
      push(a, "w:snowman_paid", %{"spot" => 0})
      assert_push "w:snowman_paid", %{coins: 3, spot: 0}
      push(b, "w:snowman_paid", %{"spot" => 0})
      refute_push "w:snowman_paid", %{}, 300

      # a finished, standing snowman can't be touched again until it starts to slump
      Process.sleep(2_600)
      push(a, "w:snowman", %{"spot" => 0})
      assert_push "w:snowman_refused", %{reason: "standing"}

      # someone who never helped isn't paid
      c = join_world("dh-snow-c-#{System.unique_integer([:positive])}", w)
      assert_push "w:snowmen", %{snowmen: [%{steps: 5, topper: "fox"} | _]}
      push(c, "w:snowman_paid", %{"spot" => 0})
      assert_push "w:snowman_refused", %{reason: "not_yours"}
      push(c, "w:snowman", %{"spot" => 9})
      assert_push "w:snowman_refused", %{reason: "no_spot"}
    end
  end
end

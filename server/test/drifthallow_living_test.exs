defmodule Server.DrifthallowLivingTest do
  @moduledoc """
  LIVING IN DRIFTHALLOW (docs/worlds/drifthallow.md), read from the committed seed: the world's own items, the Lying
  Field's seats, the five night creatures' lines and the hook's choice of today's (held to the client's vectors,
  tests/test_dh_snow.gd), then the channel on a copy of the real world: take what today's creature left, standing at
  the end of its line, once a day; another night's line is refused.
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, DayClock, Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Drifthallow

  # [day, today's line among five], shared with the client's TestDhSnow.TRAIL_DAYS
  @trail_days [[0, 2], [1, 4], [2, 3], [20786, 3], [20787, 2], [20788, 0], [20789, 1], [20790, 2]]
  @rule %{"mode" => "shuffle", "per_day" => 1, "salt" => 61}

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
      assert Enum.map(items, & &1.key) == ["dh_owl_feather", "dh_pinecone", "dh_hare_tuft", "dh_birch_curl", "dh_rosehips"]
      assert Enum.all?(items, &(&1.id in 1060..1079))
    end

    test "the hook is found by the world's name; no kit fire, chimes, lamps, bed or daily find" do
      assert Server.WorldHook.for_core(core()) == Drifthallow
      assert DailyFinds.config(core()) == []
      assert core()["hangout"] == nil
    end

    test "the Lying Field: five places to lie back in the snow" do
      seats = core()["seats"]
      assert length(seats) == 5
      assert Enum.all?(seats, &(&1["pose"] == "lie" and String.starts_with?(&1["id"], "dh_angel_")))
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
  end
end

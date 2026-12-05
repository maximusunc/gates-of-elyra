defmodule Server.FarmeadowLivingTest do
  @moduledoc """
  FARMEADOW's "living in the meadow" (docs/worlds/farmeadow.md), read from the committed seed: its own items and the
  keep's seats, and none of the kit's fire, chimes, lamps, bed or daily finds; its hook's pure rules (today's find in
  the hay, held to DayClock's shuffle like the client; whether a walk counts); then the channel on a copy of the real
  world: kites on Kite Hill (up for everyone, yours topped up, someone else's refused), the long walk (set out, too
  quick, then counted once a day and told to everyone, the door frame's names on joining), and hide and seek's find
  (only in the paddock, once a day).
  """
  use Server.ChannelCase, async: false
  alias Server.{DailyFinds, Economy, Lamps, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Farmeadow

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "farmeadow" end)
    core
  end

  defp seed_copy(c \\ nil) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "fm-#{System.unique_integer([:positive])}",
        name: "Farmeadow copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => c || core(), "profiles" => %{"2d" => %{}}}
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

  defp living, do: core()["farmeadow"]

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the meadow's own things, in Farmeadow's own range, and the hook is found" do
      items = WorldItems.from_core(core())
      assert length(items) == 4
      assert Enum.all?(items, &(&1.id in 1100..1119 and String.starts_with?(&1.key, "hz_")))
      finds = Enum.map(living()["hay"]["finds"], & &1["item"])
      assert Enum.all?(finds, &(&1 in Enum.map(items, fn i -> i.key end)))
      assert Server.WorldHook.for_core(core()) == Farmeadow
    end

    test "seats on the keep's steps, and none of the kit's furniture" do
      ids = Enum.map(core()["seats"], & &1["id"])
      assert length(ids) == 3 and Enum.all?(ids, &String.starts_with?(&1, "hz_keep_step_"))
      refute Map.has_key?(core(), "hangout")
      refute Map.has_key?(core(), "pickups")
      assert DailyFinds.config(core()) == []
      assert length(living()["kites"]["posts"]) == 5
      assert length(living()["hay"]["stacks"]) >= 5
    end
  end

  describe "pure rules" do
    test "today's find in the hay is DayClock's shuffle (the client's HzMeadow.hay_find)" do
      for day <- [0, 1, 20427, 20428, 20429] do
        assert Farmeadow.hay_find(day, 4, 23) == hd(Server.DayClock.shuffle(day, 4, 1, 23))
      end

      assert Farmeadow.hay_find(5, 0, 1) == -1
    end

    test "a walk counts only set out, long enough ago, at the door" do
      keep = {40, -1840}
      assert Farmeadow.walk_counts?(1000, 21_000, [50, -1830], keep, 120, 18)
      refute Farmeadow.walk_counts?(nil, 21_000, [50, -1830], keep, 120, 18)
      refute Farmeadow.walk_counts?(10_000, 21_000, [50, -1830], keep, 120, 18)
      refute Farmeadow.walk_counts?(1000, 21_000, [50, -1500], keep, 120, 18)
    end
  end

  describe "the channel" do
    test "kites: up for everyone, yours let out again, someone else's left be" do
      w = seed_copy()
      [px, py] = hd(living()["kites"]["posts"])["at"]
      a = join_world("fm-kite-a", w)
      assert_push "welcome", %{id: a_id}
      assert_push "w:meadow", %{kites: [], names: [], walked: false, hay: false}

      stand(a, 0, 1200)
      push(a, "w:kite", %{"post" => 0})
      assert_push "w:kite_refused", %{reason: "away"}
      Process.sleep(1600)

      stand(a, px + 10, py + 10)
      push(a, "w:kite", %{"post" => 0})
      assert_broadcast "w:kite", %{post: 0, by: ^a_id, fresh: true, left_ms: left}
      assert left == 600_000
      Process.sleep(1600)
      push(a, "w:kite", %{"post" => 0})
      assert_broadcast "w:kite", %{post: 0, fresh: false}

      b = join_world("fm-kite-b", w)
      assert_push "w:meadow", %{kites: [%{post: 0}]}
      stand(b, px + 5, py)
      push(b, "w:kite", %{"post" => 0})
      assert_push "w:kite_refused", %{reason: "taken"}
      push(b, "w:kite", %{"post" => 99})
      assert_push "w:kite_refused", %{reason: "no_post"}
    end

    test "the long walk: set out from the road's end, walk to the keep, counted once a day" do
      quick = put_in(core(), ["farmeadow", "walk", "min_seconds"], 0.3)
      w = seed_copy(quick)
      walk = living()["walk"]
      s = join_world("fm-walk-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:meadow", %{walked: false}
      before = Economy.balance(uid, "coins")

      stand(s, walk["keep"])
      push(s, "w:arrived", %{})
      assert_push "w:walk_refused", %{reason: "not_set_out"}
      Process.sleep(900)

      stand(s, walk["start"])
      push(s, "w:set_out", %{})
      stand(s, walk["keep"])
      push(s, "w:arrived", %{})
      assert_push "w:walk_refused", %{reason: "too_quick"}
      Process.sleep(900)

      stand(s, walk["start"])
      push(s, "w:set_out", %{})
      Process.sleep(400)
      stand(s, walk["keep"])
      push(s, "w:arrived", %{})
      assert_push "w:walk_ok", %{coins: 4, balance: bal, names: [name]}
      assert bal == before + 4
      assert_broadcast "w:walked", %{by: ^uid, name: ^name}

      Process.sleep(900)
      stand(s, walk["start"])
      push(s, "w:set_out", %{})
      Process.sleep(400)
      stand(s, walk["keep"])
      push(s, "w:arrived", %{})
      assert_push "w:walk_refused", %{reason: "given"}
      assert Economy.balance(uid, "coins") == before + 4

      s2 = join_world("fm-walk-2", w)
      assert_push "w:meadow", %{names: [^name], walked: false}
      _ = s2
    end

    test "hide and seek's find: in the paddock, once a day" do
      w = seed_copy()
      hay = living()["hay"]
      [[x0, y0], [x1, y1]] = hay["rect"]
      s = join_world("fm-hay-1", w)
      assert_push "welcome", %{id: uid}
      before = Economy.balance(uid, "coins")

      stand(s, 0, 1200)
      push(s, "w:hay_find", %{})
      assert_push "w:hay_refused", %{reason: "away"}
      Process.sleep(900)

      stand(s, div(x0 + x1, 2), div(y0 + y1, 2))
      push(s, "w:hay_find", %{})
      assert_push "w:hay_ok", %{coins: 3, item: key, balance: bal}
      assert bal == before + 3
      i = Farmeadow.hay_find(Server.DayClock.today(), length(hay["finds"]), hay["salt"])
      assert key == Enum.at(hay["finds"], i)["item"]
      assert_push "inventory", %{items: [_ | _]}
      assert Economy.owned_quantity(uid, Map.get(WorldItems.ids([key]), key)) == 1

      Process.sleep(900)
      push(s, "w:hay_find", %{})
      assert_push "w:hay_refused", %{reason: "given"}
    end
  end
end

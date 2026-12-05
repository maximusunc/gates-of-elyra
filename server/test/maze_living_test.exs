defmodule Server.MazeLivingTest do
  @moduledoc """
  LIVING IN THE MAZE (docs/worlds/maze.md), read from the committed seed: the maze's one item, its hook found by name,
  the pure twin (held to the client's MzMaze vectors), then the channel on a copy of the real world: the twine laid
  where the server saw you, for everyone, and told to a newcomer; clipping a dead end's topiary, paid once a UTC day,
  not again while it's crisp; and a fetch from the Mount. The secret and the heart's reward are untouched.
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, Lamps, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Maze

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {_slug, c} -> c["world_id"] == "maze" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "mz-#{System.unique_integer([:positive])}",
        name: "Maze copy",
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

  defp life, do: core()["mz_life"]
  defp pace, do: Process.sleep(650)

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the hook is found by the world's name; one item of its own; the secret and the heart are as they were" do
      assert Server.WorldHook.for_core(core()) == Maze
      assert [%{id: 1240, key: "mz_clippings"}] = WorldItems.from_core(core())
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
      assert core()["secret"]["id"] == "hedge_seed"
      assert core()["goal"]["type"] == "reach_center"
      assert length(core()["hedges"]) == 167
      assert length(life()["topiary"]["spots"]) == 12
      h = core()["hangout"]
      assert h["gestures"] == ["wave"]
      for k <- ["fire", "chimes", "lamps", "garden", "tea", "daily_finds"], do: refute(Map.has_key?(h, k))
    end

    test "can_clip?: the client's vectors (tests/test_mz_maze.gd)" do
      life_ms = 72_000_000
      fresh = 14_400_000

      for {left, want} <- [{0, true}, {-5, true}, {life_ms, false}, {life_ms - fresh + 1, false}, {life_ms - fresh, true}, {1000, true}] do
        assert Maze.can_clip?(left, life_ms, fresh) == want, "left #{left}"
      end
    end
  end

  describe "the twine" do
    test "taken at the reel, laid where the server saw you, for everyone; a newcomer is told; a new end carries on" do
      w = seed_copy()
      a = join_world("mz-tw-a", w)
      assert_push "welcome", %{id: ua}
      assert_push "w:maze", %{topiary: [], twine: []}

      stand(a, 0, 0)
      push(a, "w:twine_take", %{})
      assert_push "w:twine_refused", %{reason: "away"}

      stand(a, life()["twine"]["reel"])
      push(a, "w:twine_take", %{})
      assert_push "w:twine_taken", %{c: c}
      assert c == Maze.color(ua)
      assert_broadcast "w:twine", %{by: ^ua, seq: s0, b: true}

      # not far enough from the last point: nothing
      push(a, "w:twine_mark", %{})
      Process.sleep(150)
      refute_receive %Phoenix.Socket.Broadcast{event: "w:twine"}, 50

      [rx, ry] = life()["twine"]["reel"]
      stand(a, rx + 10, ry - 40)
      Process.sleep(130)
      push(a, "w:twine_mark", %{})
      assert_broadcast "w:twine", %{by: ^ua, seq: s1, b: false, x: x, y: y}
      assert s1 == s0 + 1 and x == round(rx + 10) and y == round(ry - 40)

      _b = join_world("mz-tw-b", w)
      assert_push "w:maze", %{twine: tw}
      assert length(tw) == 2 and Enum.all?(tw, &(&1.by == ua))

      push(a, "w:twine_drop", %{})
      assert_push "w:twine_dropped", %{}
      stand(a, rx, ry + 60)
      Process.sleep(130)
      push(a, "w:twine_mark", %{})
      refute_receive %Phoenix.Socket.Broadcast{event: "w:twine", payload: %{by: ^ua, seq: _}}, 150

      # a fresh end: its first point starts a new strand, and the seq carries on
      stand(a, life()["twine"]["reel"])
      push(a, "w:twine_take", %{})
      assert_receive %Phoenix.Socket.Broadcast{event: "w:twine", payload: %{seq: s2, b: true}}
      assert s2 == s1 + 1
    end
  end

  describe "the topiary" do
    test "clipped into a shape for everyone, paid once a UTC day; not again while crisp" do
      w = seed_copy()
      a = join_world("mz-top-a", w)
      assert_push "welcome", %{id: ua}
      [s0, s1 | _] = life()["topiary"]["spots"]

      stand(a, 0, 0)
      push(a, "w:clip", %{"n" => 0, "shape" => "fox"})
      assert_push "w:clip_refused", %{reason: "away"}

      stand(a, s0["at"])
      pace()
      push(a, "w:clip", %{"n" => 0, "shape" => "dragon"})
      assert_push "w:clip_refused", %{reason: "shape"}
      push(a, "w:clip", %{"n" => 99, "shape" => "fox"})
      assert_push "w:clip_refused", %{reason: "spot"}
      push(a, "w:clip", %{"n" => 0, "shape" => "fox"})
      assert_broadcast "w:topiary", %{n: 0, shape: "fox", by: ^ua, left_ms: l, life_ms: l}
      assert_push "w:clip_paid", %{coins: 3, item: "mz_clippings", balance: bal}
      assert bal >= 3

      pace()
      push(a, "w:clip", %{"n" => 0, "shape" => "cat"})
      assert_push "w:clip_refused", %{reason: "fresh"}

      # another dead end the same day: clipped, but no second payout
      stand(a, s1["at"])
      pace()
      push(a, "w:clip", %{"n" => 1, "shape" => "wolf"})
      assert_broadcast "w:topiary", %{n: 1, shape: "wolf"}
      refute_receive %Phoenix.Socket.Message{event: "w:clip_paid"}, 150

      # once it's past its crisp hours, anyone may clip it again (into another shape)
      [key] = for %{id: "mz_top:0:" <> _ = id} <- Lamps.lit(w), do: id
      Lamps.light(w, key, 30_000_000)
      stand(a, s0["at"])
      pace()
      push(a, "w:clip", %{"n" => 0, "shape" => "rabbit"})
      assert_broadcast "w:topiary", %{n: 0, shape: "rabbit"}
      assert [%{n: 0, shape: "rabbit"}, %{n: 1, shape: "wolf"}] =
               Enum.sort_by(Maze.snapshot(w, core()).topiary, & &1.n)

      day = Server.DayClock.day_of(System.system_time(:millisecond))
      assert Economy.granted?(ua, Maze.correlation(ua, w, day))
    end
  end

  describe "the Mount" do
    test "a fetch from the top is told to everyone; not from below, not too often" do
      w = seed_copy()
      a = join_world("mz-mt-a", w)
      assert_push "welcome", %{id: ua}
      stand(a, 0, 600)
      push(a, "w:fetch", %{"to" => "someone"})
      assert_push "w:fetch_refused", %{reason: "away"}
      stand(a, life()["mount"]["top"])
      push(a, "w:fetch", %{"to" => ua})
      assert_push "w:fetch_refused", %{reason: "to"}
      push(a, "w:fetch", %{"to" => "someone"})
      assert_broadcast "w:fetching", %{by: ^ua, to: "someone"}
      push(a, "w:fetch", %{"to" => "someone"})
      assert_push "w:fetch_refused", %{reason: "too_soon"}
    end
  end
end

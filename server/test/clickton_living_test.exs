defmodule Server.ClicktonLivingTest do
  @moduledoc """
  CLICKTON's "living in the city of bricks" (docs/worlds/clickton.md), read from the committed seed: the Lot's models and
  the pure twins (held to the client's CkAlmanac vectors), then the channel on a copy of the real world: clicking steps
  onto a model for everyone, finishing it, the thanks once a day for those who built it, taking it apart again; and the
  Harbour Wall, one brick each, in a slot the server picks.
  """
  use Server.ChannelCase, async: false
  alias Server.{UserSocket, Worlds}
  alias Server.Worlds.Clickton

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "clickton" end)
    core
  end

  # A copy of the real world whose first model is cut down to `steps` steps, so a test can finish it quickly.
  defp seed_copy(steps \\ nil) do
    world_id = Ecto.UUID.generate()
    c = core()

    c =
      if steps,
        do: update_in(c, ["clickton", "yard", "models"], fn ms -> Enum.map(ms, &Map.put(&1, "steps", steps)) end),
        else: c

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ck-#{System.unique_integer([:positive])}",
        name: "Clickton copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => c, "profiles" => %{"2d" => %{}}}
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

  defp yard_at, do: core()["clickton"]["yard"]["at"]
  defp by_wall, do: [core()["clickton"]["harbour"]["x0"] + 100, core()["clickton"]["harbour"]["foot"] - 14]

  defp pace, do: Process.sleep(650)

  setup do
    Server.Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Clickton
    end

    test "six models, each a booklet of numbered steps; the wall and the counter" do
      y = core()["clickton"]["yard"]
      assert Enum.map(y["models"], & &1["key"]) == ~w(windmill rocket sailboat tower balloon engine)
      for m <- y["models"], do: assert(m["steps"] == length(m["labels"]) and m["steps"] >= 8)
      h = core()["clickton"]["harbour"]
      assert h["cols"] * h["rows"] >= 150
      assert length(h["counter"]["bins"]) == length(h["colors"])
      # the Lot was two shops: nothing stands on it now
      for b <- core()["buildings"], [x, yy, w, hh] = b["rect"] do
        refute x < 248 and x + w > 40 and yy < 445 and yy + hh > 335, b["id"]
      end
    end

    test "the twins: the client's vectors (tests/test_ck_almanac.gd)" do
      assert Clickton.stagger(4, 1000, 500, 100) == [1800, 1700, 1600, 1500]
      assert Clickton.stagger(0, 0, 1, 1) == []
      assert Clickton.next_model(5, 6) == 0 and Clickton.next_model(2, 6) == 3 and Clickton.next_model(3, 0) == 0
    end

    test "the wall's slot: yours again, else a free one, else the oldest" do
      assert Clickton.pick_slot("u", 12, %{}, 10) == 12
      s = Clickton.pick_slot("someone", nil, %{}, 171)
      assert s in 0..170
      assert Clickton.pick_slot("someone", nil, %{}, 171) == s
      s2 = Clickton.pick_slot("someone", nil, %{s => 100}, 171)
      assert s2 != s
      full = for i <- 0..9, into: %{}, do: {i, 1000 + i}
      assert Clickton.pick_slot("x", nil, Map.put(full, 4, 5), 10) == 4
    end
  end

  describe "the Lot" do
    test "steps click on for everyone; the last finishes it; builders are thanked once a day; then it comes apart" do
      w = seed_copy(3)
      a = join_world("ck-yard-a", w)
      assert_push "welcome", %{id: ua}
      assert_push "w:yard", %{kind: "state", lefts: [], finished: false, model: m}
      assert_push "w:wall", %{bricks: []}
      b = join_world("ck-yard-b", w)
      assert_push "welcome", %{id: ub}

      # away from the plate: refused
      stand(a, 0, 600)
      push(a, "w:yard_add", %{})
      assert_push "w:yard_refused", %{reason: "away"}

      stand(a, yard_at())
      stand(b, yard_at())
      pace()
      push(a, "w:yard_add", %{})
      assert_broadcast "w:yard", %{kind: "add", model: ^m, lefts: [_], finished: false, by: ^ua}
      push(b, "w:yard_add", %{})
      assert_broadcast "w:yard", %{kind: "add", lefts: [l0, l1], by: ^ub}
      assert l0 > l1, "the top step comes off first"

      # a claim before it's finished: nothing
      push(a, "w:yard_claim", %{})
      assert_push "w:yard_claim_refused", %{reason: "not_finished"}

      pace()
      push(a, "w:yard_add", %{})
      assert_broadcast "w:yard", %{kind: "add", lefts: [_, _, _], finished: true, fresh_ms: fresh, after: after_m, builders: names}
      assert fresh > 0 and after_m == rem(m + 1, 6) and length(names) == 2

      # finished: no more steps, and not taken apart during its breather
      pace()
      push(a, "w:yard_add", %{})
      assert_push "w:yard_refused", %{reason: "finished"}
      pace()
      push(b, "w:yard_take", %{})
      assert_push "w:yard_refused", %{reason: "breather"}

      # the thanks: once a day each, only for builders
      pace()
      push(a, "w:yard_claim", %{})
      assert_push "w:yard_paid", %{coins: 4, balance: bal}
      assert bal >= 4
      pace()
      push(a, "w:yard_claim", %{})
      assert_push "w:yard_claim_refused", %{reason: "given"}
      c = join_world("ck-yard-c", w)
      push(c, "w:yard_claim", %{})
      assert_push "w:yard_claim_refused", %{reason: "not_builder"}

      # after the breather, anyone takes it apart, a step at a time; bare, the plan turns to the next page
      Server.Lamps.light(w, "ck_fresh:#{m}", 0)
      stand(c, yard_at())
      for k <- [2, 1] do
        push(c, "w:yard_take", %{})
        # (every join subscribes this test to the world again, so a broadcast can arrive more than once: match on it)
        assert_receive %Phoenix.Socket.Broadcast{event: "w:yard", payload: %{kind: "take", lefts: lefts}} when length(lefts) == k
        assert length(Clickton.yard(w, core()).lefts) == k
        pace()
      end

      push(c, "w:yard_take", %{})
      assert_broadcast "w:yard", %{kind: "take", lefts: [], finished: false, model: next}
      assert next == rem(m + 1, 6)
    end

    test "a newcomer is told what stands" do
      w = seed_copy(4)
      a = join_world("ck-yard-n1", w)
      stand(a, yard_at())
      pace()
      push(a, "w:yard_add", %{})
      assert_broadcast "w:yard", %{kind: "add"}
      _b = join_world("ck-yard-n2", w)
      assert_push "w:yard", %{kind: "state", lefts: [_]}
    end
  end

  describe "the Harbour Wall" do
    test "one brick each, in a slot the server picks; setting again changes its colour in the same slot" do
      w = seed_copy()
      a = join_world("ck-wall-a", w)
      assert_push "welcome", %{id: ua}
      stand(a, 0, 560)
      push(a, "w:wall_set", %{"color" => 2})
      assert_push "w:wall_refused", %{reason: "away"}
      stand(a, by_wall())
      pace()
      push(a, "w:wall_set", %{"color" => 99})
      assert_push "w:wall_refused", %{reason: "color"}
      push(a, "w:wall_set", %{"color" => 2})
      assert_broadcast "w:wall_brick", %{slot: slot, color: 2, by: ^ua, was: -1}
      pace()
      push(a, "w:wall_set", %{"color" => 5})
      assert_broadcast "w:wall_brick", %{slot: ^slot, color: 5, was: ^slot}
      assert [%{slot: ^slot, color: 5}] = Clickton.wall(w)

      b = join_world("ck-wall-b", w)
      assert_push "w:wall", %{bricks: [%{slot: ^slot, color: 5, by: ^ua}]}
      stand(b, by_wall())
      pace()
      push(b, "w:wall_set", %{"color" => 0})
      assert_broadcast "w:wall_brick", %{slot: other}
      assert other != slot
      assert length(Clickton.wall(w)) == 2
    end
  end
end

defmodule Server.WorldWardTest do
  @moduledoc """
  The SHARED Ruin ward state held by the per-world process: a player's companion uncovers and weights a
  plate (abstract intents), the linked slab opens, the state is queryable for a late joiner's snapshot,
  changes broadcast on the world's topic, a leaver releases their own weight, and the puzzle resets when
  the room empties. No DB — ward defs are passed straight to `ensure_started/2`.
  """
  use ExUnit.Case, async: true
  alias Server.World

  defp wid, do: "ruin-test-#{System.unique_integer([:positive])}"
  defp defs, do: [%{"id" => "gate", "latch" => true}]

  test "uncover + occupy opens the ward, and it's queryable for the join snapshot" do
    w = wid()
    World.ensure_started(w, defs())
    World.update_transform(w, "u1", %{})
    World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => "gate"})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "on" => true})

    assert [%{id: "gate", found: true, open: true}] = World.wards(w)
  end

  test "a latched ward stays open after the companion steps off" do
    w = wid()
    World.ensure_started(w, defs())
    World.update_transform(w, "u1", %{})
    World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => "gate"})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "on" => true})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "on" => false})

    assert [%{id: "gate", open: true}] = World.wards(w)
  end

  test "two players can each weight the ward; one leaving doesn't close a latched gate" do
    w = wid()
    World.ensure_started(w, defs())
    World.update_transform(w, "u1", %{})
    World.update_transform(w, "u2", %{})
    World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => "gate"})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "on" => true})
    World.apply_ward(w, "u2", %{"kind" => "occupy", "ward" => "gate", "on" => true})
    World.forget(w, "u1")

    assert [%{open: true}] = World.wards(w)
  end

  test "the puzzle resets when the room empties" do
    w = wid()
    World.ensure_started(w, defs())
    World.update_transform(w, "u1", %{})
    World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => "gate"})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "on" => true})
    assert [%{open: true}] = World.wards(w)

    World.forget(w, "u1")

    assert [%{id: "gate", found: false, open: false}] = World.wards(w)
  end

  test "ward changes broadcast on the world's state topic" do
    w = wid()
    World.ensure_started(w, defs())
    Phoenix.PubSub.subscribe(Server.PubSub, World.state_topic(w))

    World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => "gate"})

    assert_receive {:world_wards, [%{id: "gate", found: true, open: false}]}
  end

  # --- PAIRED HALL: a door that opens only when two plates are held at the same instant ---

  defp paired_defs, do: [%{"id" => "door", "plates" => ["a", "b"], "latch" => true}]

  test "a paired door opens when two players hold the two plates at once" do
    w = wid()
    World.ensure_started(w, paired_defs())
    World.update_transform(w, "u1", %{})
    World.update_transform(w, "u2", %{})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "door", "plate" => "a", "on" => true})
    assert [%{id: "door", open: false}] = World.wards(w)
    World.apply_ward(w, "u2", %{"kind" => "occupy", "ward" => "door", "plate" => "b", "on" => true})
    assert [%{id: "door", open: true}] = World.wards(w)
  end

  test "one player can hold both paired plates (the solo wedge case)" do
    w = wid()
    World.ensure_started(w, paired_defs())
    World.update_transform(w, "u1", %{})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "door", "plate" => "a", "on" => true})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "door", "plate" => "b", "on" => true})
    assert [%{id: "door", open: true}] = World.wards(w)
  end

  test "a wedge dragged and set down by one player holds its plate; a friend's companion holds the other" do
    w = wid()
    World.ensure_started(w, paired_defs())
    World.update_transform(w, "u1", %{})
    World.update_transform(w, "u2", %{})
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "drag", "plate" => "a"})
    assert [%{wedge: %{plate: "a", by: "u1", set: false}}] = World.wards(w)
    # a friend can't take it over mid-drag, nor set it down
    World.apply_ward(w, "u2", %{"kind" => "wedge", "ward" => "door", "phase" => "drag", "plate" => "b"})
    World.apply_ward(w, "u2", %{"kind" => "wedge", "ward" => "door", "phase" => "set"})
    assert [%{wedge: %{by: "u1", set: false}}] = World.wards(w)
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "set"})
    World.apply_ward(w, "u2", %{"kind" => "occupy", "ward" => "door", "plate" => "b", "on" => true})
    assert [%{id: "door", open: true, plates: %{"a" => true, "b" => true}}] = World.wards(w)
    # the Tally's "two pairs": the wedge's setter holds a plate through it
    assert Enum.sort(World.ward_holders(w, "door")) == ["u1", "u2"]
  end

  test "leaving mid-drag drops the wedge back; a set wedge keeps holding after its dragger leaves" do
    w = wid()
    World.ensure_started(w, paired_defs())
    World.update_transform(w, "u1", %{})
    World.update_transform(w, "u2", %{})
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "drag", "plate" => "a"})
    World.forget(w, "u1")
    assert [%{wedge: nil}] = World.wards(w)
    World.update_transform(w, "u1", %{})
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "drag", "plate" => "a"})
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "set"})
    World.forget(w, "u1")
    assert [%{wedge: %{set: true}, plates: %{"a" => true}}] = World.wards(w)
  end

  test "a dragger letting go frees the wedge; only the dragger can, and never once it's set" do
    w = wid()
    World.ensure_started(w, paired_defs())
    World.update_transform(w, "u1", %{})
    World.update_transform(w, "u2", %{})
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "drag", "plate" => "a"})
    World.apply_ward(w, "u2", %{"kind" => "wedge", "ward" => "door", "phase" => "drop"})
    assert [%{wedge: %{by: "u1"}}] = World.wards(w)
    World.apply_ward(w, "u1", %{"kind" => "wedge", "ward" => "door", "phase" => "drop"})
    assert [%{wedge: nil}] = World.wards(w)
    World.apply_ward(w, "u2", %{"kind" => "wedge", "ward" => "door", "phase" => "drag", "plate" => "b"})
    World.apply_ward(w, "u2", %{"kind" => "wedge", "ward" => "door", "phase" => "set"})
    World.apply_ward(w, "u2", %{"kind" => "wedge", "ward" => "door", "phase" => "drop"})
    assert [%{wedge: %{plate: "b", set: true}}] = World.wards(w)
  end

  # --- MALFORMED INTENTS: the client can send anything; none of it may crash the world's process ---

  test "malformed ward ids and plates are ignored, and the world keeps running" do
    w = wid()
    World.ensure_started(w, defs())
    World.update_transform(w, "u1", %{})
    pid = GenServer.whereis({:via, Registry, {Server.WorldRegistry, w}})

    for bad <- [%{}, [1, 2], nil, 1.5, %{"x" => 1}, String.duplicate("g", 500)] do
      World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => bad})
      World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => bad, "on" => true})
      World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "plate" => bad, "on" => true})
    end

    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "no_such_ward", "on" => true})

    assert [%{id: "gate", found: false}] = World.wards(w)
    assert GenServer.whereis({:via, Registry, {Server.WorldRegistry, w}}) == pid

    # A real intent still works afterwards.
    World.apply_ward(w, "u1", %{"kind" => "uncover", "ward" => "gate"})
    World.apply_ward(w, "u1", %{"kind" => "occupy", "ward" => "gate", "on" => true})
    assert [%{id: "gate", found: true, open: true}] = World.wards(w)
  end
end

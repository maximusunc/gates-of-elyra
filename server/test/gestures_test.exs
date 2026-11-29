defmodule Server.GesturesTest do
  use ExUnit.Case, async: true

  alias Server.Gestures

  defp world(gestures), do: %{spec: %{"core" => %{"hangout" => %{"gestures" => gestures}}}}

  test "a world offers the gestures its spec lists, and no others" do
    dz = world(["wave", "yawn", "hum"])
    assert Gestures.kinds(dz) == ["wave", "yawn", "hum"]
    assert Gestures.offered?(dz, "wave")
    refute Gestures.offered?(dz, "dance")
    refute Gestures.offered?(dz, nil)
    refute Gestures.offered?(dz, 3)
  end

  test "a world with no hangout offers none" do
    assert Gestures.kinds(%{spec: %{"core" => %{}}}) == []
    refute Gestures.offered?(%{spec: %{"core" => %{}}}, "wave")
    assert Gestures.kinds(world("wave")) == []
  end

  test "nonsense entries in the spec are dropped" do
    assert Gestures.kinds(world(["wave", 7, "", String.duplicate("x", 40), "hum"])) == ["wave", "hum"]
  end

  test "a player may gesture once per gap" do
    assert Gestures.allow?(nil, 1_000)
    refute Gestures.allow?(1_000, 1_500)
    assert Gestures.allow?(1_000, 2_000)
  end

  test "the relayed payload names who and what" do
    assert Gestures.payload("u1", "yawn") == %{by: "u1", kind: "yawn"}
  end

  test "a world's chimes, and the pace of ringing them" do
    w = %{spec: %{"core" => %{"hangout" => %{"chimes" => %{"count" => 6}}}}}
    assert Gestures.chimes(w) == 6
    assert Gestures.chime?(w, 0) and Gestures.chime?(w, 5)
    refute Gestures.chime?(w, 6) or Gestures.chime?(w, -1) or Gestures.chime?(w, "2")
    assert Gestures.chimes(%{spec: %{"core" => %{}}}) == 0
    assert Gestures.chime_allow?(nil, 0)
    refute Gestures.chime_allow?(1_000, 1_050)
    assert Gestures.chime_allow?(1_000, 1_100)
  end
end

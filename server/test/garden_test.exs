defmodule Server.GardenTest do
  # Pure rules: runs on its own, without the app (see Server.Garden).
  use ExUnit.Case, async: true

  alias Server.Garden

  @core %{
    "hangout" => %{
      "garden" => %{"spots" => [[100, 200], [114, 200], "x", [128, 200]], "herbs" => 2, "kinds" => ["moonbell", "starcup"]}
    }
  }
  @t %{grow_ms: 3_600_000, open_ms: 72_000_000, wilt_ms: 3_600_000}

  describe "the bed" do
    test "a world's bed: its spots, what a seed costs and what it may become" do
      assert Garden.bed(@core) == %{spots: [{100, 200}, {114, 200}, {128, 200}], herbs: 2, kinds: ["moonbell", "starcup"], seed_items: []}
    end

    test "defaults and bounds" do
      g = Garden.bed(%{"hangout" => %{"garden" => %{"spots" => [[0, 0]]}}})
      assert g.herbs == 2 and g.kinds == ["moonbell"]
      assert Garden.bed(%{"hangout" => %{"garden" => %{"spots" => [[0, 0]], "herbs" => 50}}}).herbs == 6
      assert Garden.bed(%{"hangout" => %{"garden" => %{"spots" => [[0, 0]], "herbs" => 0}}}).herbs == 1
      many = for i <- 1..40, do: [i, 0]
      assert length(Garden.bed(%{"hangout" => %{"garden" => %{"spots" => many}}}).spots) == 24
    end

    test "a world without one has none" do
      assert Garden.bed(%{}) == nil
      assert Garden.bed(nil) == nil
      assert Garden.bed(%{"hangout" => %{"garden" => %{"spots" => []}}}) == nil
      assert Garden.bed(%{"hangout" => %{"garden" => %{"spots" => "here"}}}) == nil
    end

    test "you plant a spot standing by it" do
      b = Garden.bed(@core)
      assert Garden.check(b, 0, [100, 230]) == {:ok, {100, 200}}
      assert Garden.check(b, 2, [150, 210]) == {:ok, {128, 200}}
      assert Garden.check(b, 0, [100, 300]) == {:error, :away}
      assert Garden.check(b, 0, nil) == {:error, :away}
      assert Garden.check(b, 3, [100, 200]) == {:error, :no_spot}
      assert Garden.check(b, -1, [100, 200]) == {:error, :no_spot}
      assert Garden.check(b, "0", [100, 200]) == {:error, :no_spot}
      assert Garden.check(nil, 0, [100, 200]) == {:error, :no_spot}
    end

    test "a calm pace" do
      assert Garden.allow?(nil, 5)
      refute Garden.allow?(1_000, 1_500)
      assert Garden.allow?(1_000, 2_000)
    end

    test "the kind a seed becomes wraps round the list" do
      assert Garden.kind(["a", "b", "c"], 0) == "a"
      assert Garden.kind(["a", "b", "c"], 4) == "b"
      assert Garden.kind(["a", "b", "c"], -2) == "c"
      assert Garden.kind([], 3) == "moonbell"
    end
  end

  describe "a planting's life" do
    test "it grows through its stages, opens after grow_ms, wilts, and is gone" do
      at = 1_000_000
      assert Garden.stage(at, at, @t) == :sprout
      assert Garden.stage(at, at - 5_000, @t) == :sprout
      assert Garden.stage(at, at + 899_999, @t) == :sprout
      assert Garden.stage(at, at + 900_000, @t) == :leafy
      assert Garden.stage(at, at + 2_160_000, @t) == :bud
      assert Garden.stage(at, at + 3_599_999, @t) == :bud
      assert Garden.stage(at, at + 3_600_000, @t) == :open
      assert Garden.stage(at, at + 3_600_000 + 71_999_999, @t) == :open
      assert Garden.stage(at, at + 75_600_000, @t) == :wilted
      assert Garden.stage(at, at + 79_200_000, @t) == :gone
    end

    test "a spot is free when nothing holds it, or what held it is gone" do
      now = 100_000_000
      plots = %{0 => %{spot: 0, at: now - 1_000, by: "a"}, 1 => %{spot: 1, at: now - 80_000_000, by: "b"}}
      refute Garden.free?(plots, 0, now, @t)
      assert Garden.free?(plots, 1, now, @t)
      assert Garden.free?(plots, 2, now, @t)
      assert Garden.live(plots, now, @t) == [plots[0]]
    end

    test "one seed each a UTC day" do
      day = 86_400_000
      now = 20_000 * day + 5_000
      plots = %{3 => %{spot: 3, at: 20_000 * day + 1_000, by: "a"}, 4 => %{spot: 4, at: 20_000 * day - 1_000, by: "b"}}
      assert Garden.planted_today?(plots, "a", now)
      refute Garden.planted_today?(plots, "b", now)
      refute Garden.planted_today?(plots, "c", now)
      assert Garden.day(now) == 20_000
    end

    test "what the client is told" do
      p = %{spot: 2, kind: "starcup", at: 5, by: "u", name: "Mossy Wren"}
      assert Garden.view(p) == %{spot: 2, kind: "starcup", at: 5, by: "u", name: "Mossy Wren"}
    end
  end

  test "the timing comes from config, an hour to open" do
    t = Garden.timing()
    assert t.grow_ms == 3_600_000
    assert t.open_ms > t.grow_ms
  end
end

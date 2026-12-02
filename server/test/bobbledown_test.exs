defmodule Server.BobbledownTest do
  @moduledoc """
  LIVING IN BOBBLEDOWN (docs/worlds/bobbledown.md): the committed seed's world-kit blocks, read by the server's own
  rules. Its own items, the fizz-pearls and puff-fluff lying about, the bubble-lamps, the Breathing Bed's seed, and
  the two daily finds: the stray breath every day and the rock sugar only on a sugar-rain day.
  """
  use ExUnit.Case, async: true
  alias Server.{DailyFinds, DayClock, Lamps, WorldItems}

  setup_all do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {_s, c} -> c["world_id"] == "bobbledown" end)
    %{core: core}
  end

  test "its own items, in its own id range", %{core: core} do
    items = WorldItems.from_core(core)
    assert Enum.map(items, & &1.key) == ["bd_fizz_pearl", "bd_puff_fluff", "bd_rock_sugar"]
    assert Enum.all?(items, &(&1.id in 1000..1019))
    assert WorldItems.pickup_items(core) == %{"bd_fizz_pearl" => 1000, "bd_puff_fluff" => 1001}
    assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
  end

  test "fizz-pearls and puff-fluff lie about and grow back", %{core: core} do
    kinds = Enum.frequencies_by(core["pickups"], & &1["kind"])
    assert kinds == %{"bd_fizz_pearl" => 12, "bd_puff_fluff" => 14}
    assert Enum.all?(core["pickups"], &(Server.Harvest.pickup_regrow_ms(&1) == 240_000))
  end

  test "the bubble-lamps", %{core: core} do
    assert Lamps.lamp_types(core) == ["bubble_lamp"]
    assert Lamps.warm_ms(core) == 600_000
    lamps = Lamps.lamps(core)
    assert map_size(lamps) >= 16
    assert Enum.all?(0..15, &Map.has_key?(lamps, "bd_lamp_#{&1}"))
  end

  test "the Breathing Bed is sown with the world's own things", %{core: core} do
    bed = Server.Garden.bed(core)
    assert length(bed.spots) == 7
    assert bed.seed_items == ["bd_fizz_pearl", "bd_puff_fluff"]
    assert bed.kinds == ["gumdrop", "puffling", "lollipop", "bubblebloom", "jellydome"]
  end

  test "a stray breath or two every day; rock sugar only on a sugar-rain day", %{core: core} do
    finds = DailyFinds.config(core)
    stray = DailyFinds.find(finds, "stray_breath")
    sugar = DailyFinds.find(finds, "rock_sugar")
    assert stray.coins == 3 and stray.item == "bd_fizz_pearl"
    assert sugar.coins == 4 and sugar.item == "bd_rock_sugar"

    days = 20_400..20_579
    assert Enum.all?(days, &(length(DailyFinds.today(stray, &1)) == 2))
    sugar_days = Enum.filter(days, &(DailyFinds.today(sugar, &1) != []))
    assert length(sugar_days) in 12..30
    assert Enum.all?(sugar_days, &(length(DailyFinds.today(sugar, &1)) == 3))
    # A sugar day's spots are judged like any find's, and other days say "not today".
    day = hd(sugar_days)
    [spot | _] = DailyFinds.today(sugar, day)
    {x, y} = Enum.at(sugar.spots, spot)
    assert DailyFinds.judge(sugar, spot, day, [x, y]) == :ok
    off = Enum.find(days, &(DailyFinds.today(sugar, &1) == []))
    assert DailyFinds.judge(sugar, spot, off, [x, y]) == {:error, "not_today"}
    assert DayClock.pick(day, length(sugar.spots), sugar.rule) == DailyFinds.today(sugar, day)
  end
end

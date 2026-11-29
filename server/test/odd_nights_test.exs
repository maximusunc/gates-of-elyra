defmodule Server.OddNightsTest do
  use ExUnit.Case, async: true

  alias Server.OddNights, as: O

  # Shared with the client (gates-of-elyra/tests/test_odd_nights.gd): keep them equal. [day, kind or nil]
  @vectors [
    {-18, "upside_down"},
    {-12, "sleepwalker"},
    {-4, "sleepwalker"},
    {-1, nil},
    {0, nil},
    {3, "upside_down"},
    {20765, "sleepwalker"},
    {20766, "upside_down"},
    {20774, "upside_down"},
    {20778, "sleepwalker"},
    {20786, nil},
    {20789, "sleepwalker"},
    {20793, "sleepwalker"},
    {20797, "upside_down"}
  ]

  test "the hash" do
    assert O.mix(0) == 1_421_339_475
    assert O.mix(1) == 3_970_179_869
    assert O.mix(-1) == 1_079_768_762
  end

  test "the shared vectors" do
    for {day, want} <- @vectors, do: assert(O.kind(day) == want, "day #{day}")
  end

  test "exactly one odd night in every block of six, both kinds over time" do
    for b <- -20..400 do
      odd = Enum.count(0..5, &(O.kind(b * 6 + &1) != nil))
      assert odd == 1
    end

    kinds = for d <- 0..3000, k = O.kind(d), k != nil, do: k
    assert "sleepwalker" in kinds and "upside_down" in kinds
  end

  test "the dev override" do
    assert O.kind(20786, "sleepwalker") == "sleepwalker"
    assert O.kind(20786, "upside_down") == "upside_down"
    assert O.kind(20765, nil) == "sleepwalker"
    assert O.kind(20786, "nonsense") == nil
  end

  defp core do
    %{
      "hangout" => %{
        "odd_nights" => %{
          "sleepwalker" => %{
            "route" => [[0, 0], [500, 0], [500, 500], [0, 500]],
            "rests" => [1, 3],
            "gift" => %{"reach" => 90, "coins" => 4}
          }
        }
      }
    }
  end

  test "a world's odd nights are read from its spec" do
    c = O.config(core())
    assert c.rests == [{500, 0}, {0, 500}] and c.reach == 90.0 and c.coins == 4
    assert O.config(%{"hangout" => %{}}) == nil
    assert O.config(nil) == nil
  end

  test "the Sleepwalker's gift" do
    c = O.config(core())
    assert O.judge_gift(nil, "sleepwalker", 0, [500, 0]) == {:error, "no_walker"}
    assert O.judge_gift(c, nil, 0, [500, 0]) == {:error, "not_tonight"}
    assert O.judge_gift(c, "upside_down", 0, [500, 0]) == {:error, "not_tonight"}
    assert O.judge_gift(c, "sleepwalker", 0, [520, 30]) == :ok
    assert O.judge_gift(c, "sleepwalker", 1, [10, 480]) == :ok
    assert O.judge_gift(c, "sleepwalker", 0, [0, 500]) == {:error, "away"}
    assert O.judge_gift(c, "sleepwalker", 5, [500, 0]) == {:error, "away"}
    assert O.judge_gift(c, "sleepwalker", "x", [500, 0]) == {:error, "away"}
    assert O.judge_gift(c, "sleepwalker", 0, nil) == {:error, "away"}
    assert O.gift_correlation("u", 1) == O.gift_correlation("u", 1)
    assert O.gift_correlation("u", 1) != O.gift_correlation("u", 2)
  end

  test "the quiet thread: one line per odd night, in order, twelve in all" do
    assert length(O.thread()) == 12
    assert O.page(20765) == "odd:20765"
    assert O.count(["moon:hushbell", "odd:1", "odd:7", "together:Ash"]) == 2
    assert O.lines(0) == []
    assert O.lines(2) == Enum.take(O.thread(), 2)
    assert O.lines(40) == O.thread()
    assert O.line(1) == hd(O.thread())
    assert O.line(12) == List.last(O.thread())
    assert O.line(13) == nil and O.line(0) == nil
    assert String.contains?(List.last(O.thread()), "first companion")
  end
end

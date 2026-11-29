defmodule Server.MoonFlowersTest do
  use ExUnit.Case, async: true

  alias Server.MoonFlowers, as: M

  # Shared with the client (gates-of-elyra/tests/test_moon_almanac.gd): keep them equal.
  @mix_vectors [{0, 0, 851_924_796}, {6807, 11, 1_141_416_093}]
  @vectors [
    {0, [0, 2, 3, 8]},
    {1, [1, 5, 9, 10]},
    {2, [4, 6, 7, 11]},
    {3, [0, 4, 5, 11]},
    {20420, [1, 2, 5, 7]},
    {20421, [1, 5, 7, 11]},
    {20422, [0, 2, 4, 10]},
    {-1, [4, 7, 9, 10]}
  ]

  @keys for i <- 0..11, do: "f#{i}"

  defp core do
    %{
      "hangout" => %{
        "moon_flowers" => %{
          "per_day" => 4,
          "reach" => 50,
          "kinds" => for({k, i} <- Enum.with_index(@keys), do: %{"key" => k, "at" => [i * 100, 0]})
        }
      }
    }
  end

  test "the shared vectors" do
    for {c, i, want} <- @mix_vectors, do: assert(M.mix(c, i) == want)
    for {day, want} <- @vectors, do: assert(M.open_today(day, 12, 4) == want)
  end

  test "every kind opens once in every cycle of three days" do
    for c <- [0, 7, 6806, 9999] do
      days = for s <- 0..2, do: M.open_today(c * 3 + s, 12, 4)
      assert Enum.all?(days, &(length(&1) == 4))
      assert days |> List.flatten() |> Enum.sort() == Enum.to_list(0..11)
    end
  end

  test "an uneven cycle still opens per_day a day" do
    assert length(M.open_today(8, 10, 4)) == 4
    assert M.open_today(8, 10, 4) |> Enum.uniq() |> length() == 4
    assert M.open_today(5, 3, 4) == [0, 1, 2]
    assert M.open_today(5, 0, 4) == []
  end

  test "the config from the spec" do
    cfg = M.config(core())
    assert length(cfg.kinds) == 12 and cfg.per_day == 4 and cfg.reach == 50.0
    assert M.config(%{}) == nil
    assert M.config(nil) == nil
    assert M.config(%{"hangout" => %{"moon_flowers" => %{"kinds" => [%{"key" => 3}]}}}) == nil
  end

  test "pressing: today's, standing by it" do
    cfg = M.config(core())
    [i | _] = M.open_today(0, 12, 4)
    key = "f#{i}"
    assert M.open_keys(cfg, 0) == Enum.map(M.open_today(0, 12, 4), &"f#{&1}")
    assert M.judge(cfg, key, 0, [i * 100 + 10, 20]) == :ok
    assert M.judge(cfg, key, 0, [i * 100 + 60, 0]) == {:error, "away"}
    assert M.judge(cfg, key, 0, nil) == {:error, "away"}
    closed = Enum.find(0..11, &(&1 not in M.open_today(0, 12, 4)))
    assert M.judge(cfg, "f#{closed}", 0, [closed * 100, 0]) == {:error, "closed"}
    assert M.judge(cfg, "nope", 0, [0, 0]) == {:error, "no_flower"}
    assert M.judge(nil, key, 0, [0, 0]) == {:error, "no_flower"}
  end

  test "pressing a garden flower: an open one of that kind, nearby" do
    spots = [{0, 0}, {100, 0}]
    open = [%{spot: 1, kind: "moonbell"}]
    assert M.judge_garden(spots, open, "moonbell", [100, 10], 64) == :ok
    assert M.judge_garden(spots, open, "moonbell", [0, 0], 64) == {:error, "away"}
    assert M.judge_garden(spots, open, "hushrose", [100, 0], 64) == {:error, "no_flower"}
    assert M.judge_garden(spots, [], "moonbell", [100, 0], 64) == {:error, "no_flower"}
    assert M.judge_garden(nil, open, "moonbell", [100, 0], 64) == {:error, "no_flower"}
  end

  test "pages and the count" do
    cfg = M.config(core())
    assert M.page("moon", "f1") == "moon:f1"
    assert M.page("garden", "moonbell") == "garden:moonbell"
    assert M.pressed_count(cfg, ["moon:f1", "moon:f2", "garden:moonbell", "moon:zz"]) == 2
    assert M.pressed_count(cfg, Enum.map(@keys, &("moon:" <> &1))) == 12
    assert M.pressed_count(nil, ["moon:f1"]) == 0
  end

  test "pace" do
    assert M.allow?(nil, 0)
    refute M.allow?(1000, 1200)
    assert M.allow?(1000, 1500)
  end
end

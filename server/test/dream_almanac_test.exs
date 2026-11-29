defmodule Server.DreamAlmanacTest do
  use ExUnit.Case, async: true

  alias Server.DreamAlmanac, as: A

  @rot ["three_stones", "lantern_log", "toadstool_ring", "sleeper_stone"]
  # Shared with the client (gates-of-elyra/tests/test_dream_almanac.gd): keep them equal.
  @vectors [
    {0, ["crooked_arch", "three_stones", "lantern_log", "toadstool_ring"]},
    {1, ["crooked_arch", "lantern_log", "toadstool_ring", "sleeper_stone"]},
    {2, ["crooked_arch", "toadstool_ring", "sleeper_stone", "three_stones"]},
    {3, ["crooked_arch", "sleeper_stone", "three_stones", "lantern_log"]},
    {20420, ["crooked_arch", "three_stones", "lantern_log", "toadstool_ring"]},
    {20421, ["crooked_arch", "lantern_log", "toadstool_ring", "sleeper_stone"]}
  ]

  test "the day from the clock" do
    assert A.day_of(0) == 0
    assert A.day_of(86_399_999) == 0
    assert A.day_of(86_400_000) == 1
    assert A.day_of(1_764_288_000_000) == 20420
    assert A.day_of(-1) == -1
  end

  test "the shared vectors" do
    for {day, want} <- @vectors, do: assert(A.today(day, 4, "crooked_arch", @rot) == want)
  end

  test "edges" do
    assert A.rotating_index(0, 5, 4) == -1
    assert A.rotating_index(2, 5, 0) == -1
    assert A.rotating_index(1, -1, 4) == 3
  end

  defp world do
    rot =
      Enum.with_index(@rot, fn k, i -> %{"key" => k, "position" => [i * 1000, 0]} end)

    %{
      spec: %{
        "core" => %{
          "secret" => %{
            "reveal" => %{
              "type" => "dream",
              "landmark" => "crooked_arch",
              "spots" => [[0, 0], [1, 1], [2, 2], [3, 3]],
              "daily" => %{"rotating" => rot, "reward" => %{"coins" => 3}, "claim_radius" => 150}
            }
          }
        }
      }
    }
  end

  test "a world's daily dreams are read from its secret" do
    d = A.daily(world())
    assert d.fixed == "crooked_arch" and d.spots == 4 and d.coins == 3 and length(d.rotating) == 4
    assert A.daily(%{spec: %{"core" => %{}}}) == nil
  end

  test "a gift is honoured only for today's dreams, standing at them" do
    d = A.daily(world())
    # day 0 dreams three_stones (0,0), lantern_log (1000,0), toadstool_ring (2000,0); sleeper_stone rests
    assert A.judge(d, "three_stones", 0, [10, 10]) == :ok
    assert A.judge(d, "lantern_log", 0, [1000, 100]) == :ok
    assert A.judge(d, "sleeper_stone", 0, [3000, 0]) == {:error, "not_today"}
    assert A.judge(d, "three_stones", 0, [500, 0]) == {:error, "away"}
    assert A.judge(d, "three_stones", 0, nil) == {:error, "away"}
    assert A.judge(d, "crooked_arch", 0, [0, 0]) == {:error, "no_dream"}
    assert A.judge(nil, "three_stones", 0, [0, 0]) == {:error, "no_dream"}
  end

  test "a day's gift has one correlation id, different by key and day" do
    a = A.gift_correlation("u1", "three_stones", 7)
    assert a == A.gift_correlation("u1", "three_stones", 7)
    refute a == A.gift_correlation("u1", "three_stones", 8)
    refute a == A.gift_correlation("u1", "lantern_log", 7)
    refute a == A.gift_correlation("u2", "three_stones", 7)
  end
end

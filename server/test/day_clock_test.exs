defmodule Server.DayClockTest do
  # The world kit's clock rules (Server.DayClock). The VECTORS are shared with the client's twin
  # (gates-of-elyra/tests/test_day_clock.gd): keep them equal.
  use ExUnit.Case, async: true

  alias Server.DayClock, as: D

  # [day, salt, occasional(day, 5, 3, salt)]
  @occasional [[-13, 0, -1], [-13, 7, -1], [-1, 0, -1], [-1, 7, 1], [0, 0, 1], [0, 7, -1], [5, 0, -1], [5, 7, -1],
               [20765, 0, 2], [20765, 7, -1], [20786, 0, 0], [20786, 7, -1], [20790, 0, -1], [20790, 7, -1],
               [20801, 0, -1], [20801, 7, -1]]
  # [day, rotate(day, 5, 2)]
  @rotate [[-3, [0, 4]], [0, [0, 1]], [1, [2, 3]], [20786, [2, 3]], [20787, [0, 4]]]
  # [day, salt, shuffle(day, 7, 2, salt)]
  @shuffle [[-4, 0, [2, 6]], [-4, 11, [0, 4]], [0, 0, [2, 3]], [0, 11, [1, 5]], [1, 0, [0, 1]], [1, 11, [4, 6]],
            [2, 0, [5, 6]], [2, 11, [2, 3]], [20786, 0, [1, 2]], [20786, 11, [0, 2]], [20787, 0, [0, 6]],
            [20787, 11, [3, 5]]]

  test "the hashes match the client's" do
    assert [D.mix(0, 0), D.mix(5, 7), D.mix(-2, 3)] == [1_421_339_475, 1_998_370_942, 992_141_043]
    assert [D.shuffle_mix(3, 4, 0), D.shuffle_mix(3, 4, 9)] == [2_337_079_350, 933_119_303]
  end

  test "the shared vectors" do
    for [d, s, want] <- @occasional, do: assert(D.occasional(d, 5, 3, s) == want, "occasional #{d} #{s}")
    for [d, want] <- @rotate, do: assert(D.rotate(d, 5, 2) == want, "rotate #{d}")
    for [d, s, want] <- @shuffle, do: assert(D.shuffle(d, 7, 2, s) == want, "shuffle #{d} #{s}")
  end

  test "occasional: exactly one odd day in every block" do
    for every <- [3, 6, 10], salt <- [0, 4], b <- -10..200 do
      assert Enum.count(0..(every - 1), &(D.occasional(b * every + &1, every, 2, salt) >= 0)) == 1
    end
  end

  test "occasional with Dozewood's numbers is Odd Nights" do
    for d <- -50..3000 do
      want =
        case Server.OddNights.kind(d) do
          nil -> -1
          "sleepwalker" -> 0
          "upside_down" -> 1
        end

      assert D.occasional(d, 6, 2, 0) == want
    end
  end

  test "rotate comes round evenly" do
    counts = Enum.frequencies(Enum.flat_map(0..99, &D.rotate(&1, 5, 2)))
    assert counts == %{0 => 40, 1 => 40, 2 => 40, 3 => 40, 4 => 40}
    assert D.rotate(3, 0, 2) == []
    assert D.rotate(3, 2, 9) == [0, 1]
  end

  test "shuffle: every one once a cycle; with salt 0 it is the moon-flowers' calendar" do
    for c <- 0..30 do
      days = Enum.flat_map(0..3, &D.shuffle(c * 4 + &1, 7, 2, 3))
      assert Enum.sort(Enum.uniq(days)) == Enum.to_list(0..6)
    end

    for d <- -20..400, do: assert(D.shuffle(d, 12, 4, 0) == Server.MoonFlowers.open_today(d, 12, 4))
  end

  test "pick reads a spec rule" do
    assert D.pick(20786, 4, nil) == [0, 1, 2, 3]
    assert D.pick(20786, 4, %{}) == [0, 1, 2, 3]
    assert D.pick(20786, 5, %{"mode" => "rotate", "per_day" => 2}) == [2, 3]
    assert D.pick(20786, 7, %{"mode" => "shuffle", "per_day" => 2, "salt" => 11}) == [0, 2]
    assert D.pick(20786, 0, %{}) == []

    rule = %{"mode" => "shuffle", "per_day" => 1, "salt" => 5, "occasional" => %{"every" => 3, "salt" => 2}}
    assert Enum.map(20786..20791, &D.pick(&1, 4, rule)) == [[], [], [], [0], [], [2]]
  end
end

defmodule Server.DreamStaysTest do
  use ExUnit.Case, async: false

  alias Server.DreamStays, as: D

  test "a finished dream starts one; while it swims, another leaves it be; after, a new one" do
    assert D.next(nil, 1_000, 600) == {:new, {1_000, 1_600}}
    assert D.next({1_000, 1_600}, 1_200, 600) == {:keep, {1_000, 1_600}}
    assert D.next({1_000, 1_600}, 1_600, 600) == {:new, {1_600, 2_200}}
  end

  test "the shared state, per world" do
    case Process.whereis(D) do
      nil -> start_supervised!(D)
      _ -> :ok
    end

    D.reset()
    assert D.current("w") == nil
    {:new, {s, u}} = D.stay("w")
    assert u - s == D.stay_ms()
    assert D.current("w") == {s, u}
    assert {:keep, {^s, ^u}} = D.stay("w")
    assert D.current("other") == nil
  end
end

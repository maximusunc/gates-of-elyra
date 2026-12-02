defmodule Server.LampsTest do
  # Pure rules plus the small GenServer: runs on its own, without the app (see Server.Lamps).
  use ExUnit.Case, async: false

  alias Server.Lamps

  @core %{
    "hangout" => %{"lamps" => %{"type" => "dz_hanging_lamp"}},
    "props" => [
      %{"id" => "lamp_a", "type" => "dz_hanging_lamp", "position" => [100, 200]},
      %{"id" => "lamp_b", "type" => "dz_hanging_lamp", "position" => [-300, 40]},
      %{"id" => "hammock", "type" => "dz_hammock", "position" => [0, 0]},
      %{"id" => "broken", "type" => "dz_hanging_lamp"}
    ]
  }

  describe "the rules" do
    test "a world's lamps are the props of its lamp type" do
      assert Lamps.lamp_type(@core) == "dz_hanging_lamp"
      assert Lamps.lamps(@core) == %{"lamp_a" => {100, 200}, "lamp_b" => {-300, 40}}
    end

    test "a world without a lamps block has none" do
      assert Lamps.lamp_type(%{"props" => @core["props"]}) == nil
      assert Lamps.lamps(%{"props" => @core["props"]}) == %{}
      assert Lamps.lamps(nil) == %{}
      assert Lamps.lamp_type(%{"hangout" => %{"lamps" => %{"type" => ""}}}) == nil
    end

    test "a lamp can be lit standing near it" do
      assert Lamps.check(@core, "lamp_a", [110, 230]) == {:ok, {100, 200}}
      assert Lamps.check(@core, "lamp_b", [-300 + 79, 40]) == {:ok, {-300, 40}}
    end

    test "but not from afar, nor from nowhere" do
      assert Lamps.check(@core, "lamp_a", [100, 300]) == {:error, :too_far}
      assert Lamps.check(@core, "lamp_a", nil) == {:error, :too_far}
      assert Lamps.check(@core, "lamp_a", ["x", 1]) == {:error, :too_far}
    end

    test "only one of this world's lamps" do
      assert Lamps.check(@core, "hammock", [0, 0]) == {:error, :no_lamp}
      assert Lamps.check(@core, "nope", [0, 0]) == {:error, :no_lamp}
      assert Lamps.check(@core, "broken", [0, 0]) == {:error, :no_lamp}
      assert Lamps.check(@core, 7, [100, 200]) == {:error, :no_lamp}
      assert Lamps.check(%{}, "lamp_a", [100, 200]) == {:error, :no_lamp}
    end

    test "touches are paced" do
      assert Lamps.allow?(nil, 0)
      refute Lamps.allow?(1_000, 1_200)
      assert Lamps.allow?(1_000, 1_400)
    end

    test "a lamp stays warm ten minutes by default" do
      assert Lamps.warm_ms() == 600_000
    end
  end

  describe "the shared state" do
    # The app already runs Server.Lamps under `mix test`; standalone (no app) it is started here.
    setup do
      if Process.whereis(Lamps), do: Lamps.reset(), else: start_supervised!(Lamps)
      :ok
    end

    test "a lit lamp is warm for everyone in that world, and only that world" do
      assert Lamps.lit("w1") == []
      refute Lamps.warm?("w1", "lamp_a")
      assert Lamps.light("w1", "lamp_a", 60_000) == 60_000
      assert Lamps.warm?("w1", "lamp_a")
      refute Lamps.warm?("w2", "lamp_a")
      assert [%{id: "lamp_a", left_ms: left}] = Lamps.lit("w1")
      assert left > 59_000 and left <= 60_000
      assert Lamps.lit("w2") == []
    end

    test "lit lamps are listed by id" do
      Lamps.light("w1", "lamp_b", 60_000)
      Lamps.light("w1", "lamp_a", 60_000)
      assert Enum.map(Lamps.lit("w1"), & &1.id) == ["lamp_a", "lamp_b"]
    end

    test "it dims once its time is up" do
      Lamps.light("w1", "lamp_a", 30)
      assert Lamps.warm?("w1", "lamp_a")
      Process.sleep(60)
      refute Lamps.warm?("w1", "lamp_a")
      assert Lamps.lit("w1") == []
    end

    test "touching a warm lamp tops it back up" do
      Lamps.light("w1", "lamp_a", 30)
      Lamps.light("w1", "lamp_a", 60_000)
      Process.sleep(60)
      assert Lamps.warm?("w1", "lamp_a")
    end

    test "reset dims them all" do
      Lamps.light("w1", "lamp_a", 60_000)
      Lamps.reset()
      assert Lamps.lit("w1") == []
    end
  end
end

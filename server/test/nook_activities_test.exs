defmodule Server.NookActivitiesTest do
  use ExUnit.Case, async: true
  alias Server.NookActivities, as: A

  describe "activity/1 (what a player relays they're doing in their nook)" do
    test "a known kind, alone or with up to two details" do
      assert A.activity("read") == "read"
      assert A.activity("read:lamp_round") == "read:lamp_round"
      assert A.activity("knit:scarf:lilac") == "knit:scarf:lilac"
      assert A.activity("whittle:fox") == "whittle:fox"
      assert A.activity("watch") == "watch"
    end

    test "anything else is dropped" do
      assert A.activity(nil) == nil
      assert A.activity("") == nil
      assert A.activity(3) == nil
      assert A.activity("dance") == nil
      assert A.activity("read:") == nil
      assert A.activity("read:a:b:c") == nil
      assert A.activity("read:Lamp") == nil
      assert A.activity("read:<b>") == nil
      assert A.activity("read:" <> String.duplicate("a", 17)) == nil
      assert A.activity("whittle:" <> String.duplicate("a", 16) <> ":" <> String.duplicate("b", 16)) == nil
    end
  end

  @core %{
    "hangout" => %{
      "nooks" => %{
        "activities" => %{
          "knit" => %{
            "seconds" => 180,
            "pieces" => [%{"key" => "scarf"}, %{"key" => "beanie"}, %{"key" => "Bad!"}],
            "colors" => [%{"key" => "moss"}, %{"key" => "clay"}]
          },
          "whittle" => %{"seconds" => 120, "subjects" => [%{"key" => "fox"}, %{"key" => "owl"}]},
          "show" => %{"spots" => 3}
        }
      }
    }
  }

  describe "crafts/1 (what can be made here)" do
    test "every piece and colour, and every subject, with their times" do
      c = A.crafts(@core)
      assert c.spots == 3
      assert c.kinds["knit"].need_ms == 180_000
      assert Enum.sort(c.kinds["knit"].keys) == ["knit:beanie:clay", "knit:beanie:moss", "knit:scarf:clay", "knit:scarf:moss"]
      assert c.kinds["whittle"] == %{need_ms: 120_000, keys: ["whittle:fox", "whittle:owl"]}
      assert A.craft_kind(c, "knit:scarf:moss") == {:ok, "knit"}
      assert A.craft_kind(c, "whittle:owl") == {:ok, "whittle"}
      assert A.craft_kind(c, "knit:scarf:gold") == :error
      assert A.craft_kind(c, 7) == :error
    end

    test "a world that makes nothing" do
      assert A.crafts(%{}) == nil
      assert A.crafts(nil) == nil
      assert A.crafts(%{"hangout" => %{"nooks" => %{"activities" => %{"kinds" => []}}}}) == nil
    end
  end

  describe "working at a piece" do
    setup do
      %{c: A.crafts(@core)}
    end

    test "start, stop and carry on: the time adds up, never past the piece's time", %{c: c} do
      {:ok, wip, run} = A.start(c, %{}, nil, "knit:scarf:moss", 1_000)
      assert wip == %{"knit:scarf:moss" => 0}
      assert run == %{key: "knit:scarf:moss", since: 1_000}
      wip = A.stop(c, wip, run, 61_000)
      assert wip == %{"knit:scarf:moss" => 60_000}
      {:ok, wip, run} = A.start(c, wip, nil, "knit:scarf:moss", 500_000)
      assert wip == %{"knit:scarf:moss" => 60_000}
      assert A.done_ms(c, wip, run, "knit:scarf:moss", 530_000) == 90_000
      assert A.stop(c, wip, run, 9_000_000) == %{"knit:scarf:moss" => 180_000}
    end

    test "starting another piece puts the first down (its time kept)", %{c: c} do
      {:ok, wip, run} = A.start(c, %{}, nil, "knit:scarf:moss", 0)
      {:ok, wip, run} = A.start(c, wip, run, "whittle:fox", 30_000)
      assert wip == %{"knit:scarf:moss" => 30_000, "whittle:fox" => 0}
      assert run.key == "whittle:fox"
      assert A.start(c, wip, run, "knit:throne:gold", 0) == {:error, :bad}
    end

    test "finishing: only the running piece, once its time is in (a little slack)", %{c: c} do
      {:ok, wip, run} = A.start(c, %{}, nil, "whittle:owl", 0)
      assert A.finish(c, wip, run, %{}, "whittle:owl", 60_000) == {:error, :not_yet, 60_000}
      assert A.finish(c, wip, run, %{}, "whittle:fox", 120_000) == {:error, :not_working}
      assert A.finish(c, wip, nil, %{}, "whittle:owl", 120_000) == {:error, :not_working}
      assert {:ok, wip2, made} = A.finish(c, wip, run, %{"whittle:owl" => 1}, "whittle:owl", 120_000 - A.slack_ms())
      assert wip2 == %{}
      assert made == %{"whittle:owl" => 2}
    end

    test "at most twelve pieces on the go: the least done is let go", %{c: c} do
      wip = for i <- 1..12, into: %{}, do: {"k#{i}", i * 1_000}
      {:ok, wip, _} = A.start(c, wip, nil, "knit:scarf:clay", 0)
      assert map_size(wip) == 12
      refute Map.has_key?(wip, "k1")
      assert wip["knit:scarf:clay"] == 0
    end
  end

  describe "on show" do
    test "things you've made, once each, as many as there are spots" do
      made = %{"knit:scarf:moss" => 2, "whittle:fox" => 1, "whittle:owl" => 0}
      assert A.show(made, ["knit:scarf:moss", "whittle:fox"], 3) == {:ok, ["knit:scarf:moss", "whittle:fox"]}
      assert A.show(made, [], 3) == {:ok, []}
      assert A.show(made, ["whittle:owl"], 3) == {:error, :bad}
      assert A.show(made, ["whittle:fox", "whittle:fox"], 3) == {:error, :bad}
      assert A.show(made, ["knit:scarf:moss", "whittle:fox"], 1) == {:error, :bad}
      assert A.show(made, "whittle:fox", 3) == {:error, :bad}
      assert A.keep_show(made, ["whittle:owl", "whittle:fox", "gone", "knit:scarf:moss"], 1) == ["whittle:fox"]
      assert A.keep_show(nil, ["x"], 3) == []
    end
  end
end

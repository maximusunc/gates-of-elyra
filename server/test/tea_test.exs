defmodule Server.TeaTest do
  # Pure rules: runs on its own, without the app (see Server.Tea).
  use ExUnit.Case, async: true

  alias Server.Tea

  @core %{"hangout" => %{"tea" => %{"kettle" => [250, 772], "herbs" => 2}}}

  describe "the items" do
    test "three herbs and a cup, with free ids of their own" do
      ids = Enum.map(Tea.item_defs(), & &1.item_def_id)
      assert ids == [245, 246, 247, 248]
      assert Tea.cup_id() == 248
      cup = List.last(Tea.item_defs())
      assert cup.category == "drink" and cup.stackable
      assert cup.base_attributes["key"] == "drowse_tea"
      refute Map.has_key?(cup.base_attributes, "sell")
    end

    test "herbs are materials the fishmonger buys for a coin" do
      for h <- Enum.take(Tea.item_defs(), 3) do
        assert h.category == "material"
        assert h.base_attributes["sell"] == 1
      end
    end

    test "a herb pickup's kind names its item" do
      assert Tea.herb_item("drowsy_blossom") == 245
      assert Tea.herb_item("moss_mint") == 246
      assert Tea.herb_item("sleepbud") == 247
      assert Tea.herb_item("stone") == nil
      assert Tea.pickup_items() == %{"drowsy_blossom" => 245, "moss_mint" => 246, "sleepbud" => 247}
    end
  end

  describe "the kettle" do
    test "a world's kettle and how many herbs a cup takes" do
      assert Tea.kettle(@core) == %{at: {250, 772}, per_cup: 2, ingredients: []}
      assert Tea.kettle(%{"hangout" => %{"tea" => %{"kettle" => [0, 0]}}}).per_cup == 2
      assert Tea.kettle(%{"hangout" => %{"tea" => %{"kettle" => [0, 0], "herbs" => 40}}}).per_cup == 6
      assert Tea.kettle(%{"hangout" => %{"tea" => %{"kettle" => [0, 0], "herbs" => 0}}}).per_cup == 1
    end

    test "a world without one has none" do
      assert Tea.kettle(%{}) == nil
      assert Tea.kettle(nil) == nil
      assert Tea.kettle(%{"hangout" => %{"tea" => %{"kettle" => "here"}}}) == nil
    end

    test "you brew standing near it" do
      k = Tea.kettle(@core)
      assert Tea.at_kettle?(k, [250, 840])
      assert Tea.at_kettle?(k, [190, 820])
      refute Tea.at_kettle?(k, [250, 900])
      refute Tea.at_kettle?(k, nil)
      refute Tea.at_kettle?(nil, [250, 772])
    end

    test "near? needs both positions" do
      assert Tea.near?([0, 0], [100, 100], 150)
      refute Tea.near?([0, 0], [200, 0], 150)
      refute Tea.near?(nil, [0, 0], 150)
      refute Tea.near?([0, 0], [0], 150)
    end
  end

  describe "picking herbs" do
    test "two from the biggest stacks" do
      assert Tea.pick(%{245 => 5, 246 => 1}, 2) == {:ok, [{245, 2}]}
      assert Tea.pick(%{245 => 1, 246 => 1}, 2) == {:ok, [{245, 1}, {246, 1}]}
      assert Tea.pick(%{245 => 2, 246 => 3, 247 => 3}, 2) == {:ok, [{246, 1}, {247, 1}]}
    end

    test "ties go to the lower id" do
      assert Tea.pick(%{245 => 1, 246 => 1, 247 => 1}, 1) == {:ok, [{245, 1}]}
    end

    test "not enough herbs is refused" do
      assert Tea.pick(%{245 => 1}, 2) == {:error, :not_enough}
      assert Tea.pick(%{}, 2) == {:error, :not_enough}
      assert Tea.pick(%{245 => -3, 246 => 1}, 2) == {:error, :not_enough}
    end

    test "only herbs count" do
      assert Tea.pick(%{243 => 9, 248 => 9}, 2) == {:error, :not_enough}
      assert Tea.pick(%{243 => 9, 247 => 2}, 2) == {:ok, [{247, 2}]}
    end
  end

  describe "pace" do
    test "each act has its own gap" do
      assert Tea.allow?(:sip, nil, 0)
      refute Tea.allow?(:sip, 1_000, 2_000)
      assert Tea.allow?(:sip, 1_000, 3_500)
      refute Tea.allow?(:brew, 1_000, 1_500)
      assert Tea.allow?(:brew, 1_000, 1_800)
      assert Tea.allow?(:give, 0, 800)
    end
  end
end

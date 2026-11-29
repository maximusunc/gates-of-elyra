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
end

defmodule Server.RuinLivingTest do
  @moduledoc """
  KEEPING THE SANCTUARY (docs/worlds/the-ruin.md), read from the committed seed: the Ruin's three items, its hook found
  by name, the pure twins (held to the client's RuGroveLight and RuKeeping vectors), then the channel on a copy of the
  real world: sconces lit only near a fire, for everyone, paid once a UTC day; a rubbing only of a lit carving, for a
  stick of charcoal, once; a grove-lily only where the light rests; lilies at the Warden's lantern once the door is
  open; the Tally counting each opening once, and whether two pairs held it. The wards and the secret are untouched.
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, Lamps, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Ruin

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {_slug, c} -> c["world_id"] == "the-ruin" end)
    core
  end

  defp seed_copy(core \\ core()) do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ru-#{System.unique_integer([:positive])}",
        name: "Ruin copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => core, "profiles" => %{"2d" => %{}}}
      })

    world_id
  end

  defp join_world(token, world_id) do
    {:ok, socket} = connect(UserSocket, %{"token" => token})
    {:ok, _reply, socket} = subscribe_and_join(socket, "world:" <> world_id, %{})
    socket
  end

  defp stand(s, [x, y]), do: stand(s, x, y)

  defp stand(s, x, y) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  defp life, do: core()["ru_life"]
  defp sconce(id), do: Enum.find(life()["sconces"], &(&1["id"] == id))
  defp prop(id), do: Enum.find(core()["props"], &(&1["id"] == id))["position"]
  defp item(key), do: Map.fetch!(WorldItems.ids([key]), key)

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the hook is found by name; three items of its own; the wards and the secret are as they were" do
      assert Server.WorldHook.for_core(core()) == Ruin

      assert [%{id: 1360, key: "ru_charcoal"}, %{id: 1361, key: "ru_rubbing"}, %{id: 1362, key: "ru_grove_lily"}] =
               Enum.sort_by(WorldItems.from_core(core()), & &1.id)

      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
      assert core()["secret"]["reveal"]["type"] == "ward_open"
      assert Enum.map(core()["ruin"]["wards"], & &1["id"]) == ["threshold_gate", "warren_passage", "cistern_light", "paired_hall"]
      assert length(life()["sconces"]) == 17
      assert length(life()["carvings"]) == 13
    end

    test "grove_rest: the client's vectors (tests/test_ru_grove_light.gd)" do
      cfg = %{"period_s" => 1440, "rest_s" => 180, "salt_s" => 0, "places" => List.duplicate([0, 0], 6)}

      for {ms, want} <- [{0, 0}, {179_999, 0}, {180_000, -1}, {240_000, 1}, {1_439_999, -1}, {1_440_000, 0},
                         {1_300_000, 5}, {-1, -1}, {-120_000, 5}, {1_796_511_750_000, 3}] do
        assert Ruin.grove_rest(ms, cfg) == want, "at #{ms}"
      end
    end

    test "carving_lit?: the client's vectors (tests/test_ru_keeping.gd)" do
      vectors = [
        {["torch"], [], [], -1, false, true},
        {["sconce:ru_sc_rock"], [], [], -1, false, false},
        {["sconce:ru_sc_rock"], ["ru_sc_rock"], [], -1, false, true},
        {["ward:cistern_light"], [], ["cistern_light"], -1, false, true},
        {["grove:0"], [], [], 2, false, false},
        {["grove:0"], [], [], 0, false, true},
        {["sconce:ru_sc_gal_ne", "rite"], [], [], -1, true, true},
        {["sconce:ru_sc_gal_ne", "rite"], ["ru_sc_gal_ne"], [], -1, false, true},
        {[], [], [], -1, false, false}
      ]

      for {lit_by, sc, wa, grove, rite, want} <- vectors do
        st = %{sconces: MapSet.new(sc), wards: MapSet.new(wa), grove: grove, rite: rite}
        assert Ruin.carving_lit?(lit_by, st) == want, inspect(lit_by)
      end
    end
  end

  describe "the lamps" do
    test "lit only near a fire, for everyone, paid once a UTC day; a lit one carries the flame on; told to a newcomer" do
      w = seed_copy()
      a = join_world("ru-lamp-a", w)
      assert_push "welcome", %{id: ua}
      assert_push "w:ruin", %{sconces: [], lilies: [], tally: %{n: 0, two: 0}, rubbed: []}

      stand(a, sconce("ru_sc_sanctum")["at"])
      push(a, "w:lamp", %{"id" => "ru_sc_sanctum"})
      assert_push "w:lamp_refused", %{reason: "no_fire"}

      push(a, "w:lamp", %{"id" => "ru_sc_thr"})
      assert_push "w:lamp_refused", %{reason: "away"}

      push(a, "w:lamp", %{"id" => "nope"})
      assert_push "w:lamp_refused", %{reason: "sconce"}

      Process.sleep(1600)
      stand(a, sconce("ru_sc_thr")["at"])
      push(a, "w:lamp", %{"id" => "ru_sc_thr"})
      assert_broadcast "w:sconce", %{id: "ru_sc_thr", by: ^ua, left_ms: burn}
      assert burn == life()["burn_s"] * 1000
      assert_push "w:flame_paid", %{coins: 4, balance: bal}
      assert bal >= 4

      # far from any torch, but beside the one just lit: it carries on, and no second payout today
      Process.sleep(1600)
      stand(a, sconce("ru_sc_sp_thr")["at"])
      push(a, "w:lamp", %{"id" => "ru_sc_sp_thr"})
      assert_broadcast "w:sconce", %{id: "ru_sc_sp_thr"}
      refute_receive %Phoenix.Socket.Message{event: "w:flame_paid"}, 150

      push(a, "w:lamp", %{"id" => "ru_sc_sp_thr"})
      assert_push "w:lamp_refused", %{reason: "too_soon"}

      _b = join_world("ru-lamp-b", w)
      assert_push "w:ruin", %{sconces: sc}
      assert Enum.map(sc, & &1.id) |> Enum.sort() == ["ru_sc_sp_thr", "ru_sc_thr"]

      day = Server.DayClock.day_of(System.system_time(:millisecond))
      assert Economy.granted?(ua, Ruin.flame_correlation(ua, w, day))
    end
  end

  describe "rubbings" do
    test "only of a lit carving, for a stick of charcoal, once; remembered on the next visit" do
      w = seed_copy()
      a = join_world("ru-rub-a", w)
      assert_push "welcome", %{id: ua}

      stand(a, prop("rf_carving"))
      push(a, "w:rub", %{"id" => "rf_carving"})
      assert_push "w:rub_refused", %{reason: "dark"}

      # The Rockfall's sconce is beyond every torch: its flame comes along from the Threshold's.
      Process.sleep(2100)
      stand(a, sconce("ru_sc_thr")["at"])
      push(a, "w:lamp", %{"id" => "ru_sc_thr"})
      assert_broadcast "w:sconce", %{id: "ru_sc_thr"}

      Process.sleep(2100)
      stand(a, sconce("ru_sc_rock")["at"])
      push(a, "w:lamp", %{"id" => "ru_sc_rock"})
      assert_broadcast "w:sconce", %{id: "ru_sc_rock"}

      stand(a, prop("rf_carving"))
      push(a, "w:rub", %{"id" => "rf_carving"})
      assert_push "w:rub_refused", %{reason: "charcoal"}

      {:ok, _} = Economy.grant_stack(ua, item("ru_charcoal"), 2)
      Process.sleep(2100)
      push(a, "w:rub", %{"id" => "rf_carving"})
      assert_push "w:rubbed", %{id: "rf_carving", again: false}

      Process.sleep(2100)
      push(a, "w:rub", %{"id" => "rf_carving"})
      assert_push "w:rubbed", %{id: "rf_carving", again: true}

      assert Economy.owned_quantity(ua, item("ru_charcoal")) == 1
      assert Economy.owned_quantity(ua, item("ru_rubbing")) == 1

      _a2 = join_world("ru-rub-a", w)
      assert_push "w:ruin", %{rubbed: ["rf_carving"]}
    end
  end

  describe "grove-lilies" do
    test "picked only where the light rests, by it, once a visit" do
      # The light rests all the time in this copy, so the test never waits on the clock.
      grove = Map.put(life()["grove"], "rest_s", 240)
      c = put_in(core(), ["ru_life", "grove"], grove)
      w = seed_copy(c)
      a = join_world("ru-lily-a", w)
      assert_push "welcome", %{id: _ua}

      k = Ruin.grove_rest(System.system_time(:millisecond), grove)
      n = length(grove["places"])
      other = rem(k + 2, n)
      [ox, oy] = grove["lily_off"]
      spot = fn i -> [x, y] = Enum.at(grove["places"], i); [x + ox, y + oy] end

      stand(a, spot.(other))
      push(a, "w:lily", %{"k" => other})
      assert_push "w:lily_refused", %{reason: "closed"}

      push(a, "w:lily", %{"k" => k})
      assert_push "w:lily_refused", %{reason: "away"}

      # the light may have moved on in the moment between; ask where it rests now
      k = Ruin.grove_rest(System.system_time(:millisecond), grove)
      stand(a, spot.(k))
      push(a, "w:lily", %{"k" => k})
      assert_push "w:lily_picked", %{k: ^k}
      push(a, "w:lily", %{"k" => k})
      assert_push "w:lily_refused", %{reason: "picked"}
    end
  end

  describe "the Warden's post and the Tally" do
    test "two pairs open the door: counted once; a lily laid lies for everyone" do
      w = seed_copy()
      a = join_world("ru-tally-a", w)
      assert_push "welcome", %{id: ua}
      b = join_world("ru-tally-b", w)
      assert_push "welcome", %{id: ub}

      {:ok, _} = Economy.grant_stack(ua, item("ru_grove_lily"), 1)
      stand(a, life()["lantern"]["foot"])
      push(a, "w:lay", %{})
      assert_push "w:lay_refused", %{reason: "shut"}

      push(a, "ward", %{"kind" => "occupy", "ward" => "paired_hall", "plate" => "a", "on" => true})
      push(b, "ward", %{"kind" => "occupy", "ward" => "paired_hall", "plate" => "b", "on" => true})
      Process.sleep(120)

      push(a, "w:passed", %{})
      assert_broadcast "w:tally", %{n: 1, two: 1, by: by}
      assert Enum.sort(by) == Enum.sort([ua, ub])
      push(b, "w:passed", %{})
      refute_receive %Phoenix.Socket.Broadcast{event: "w:tally", payload: %{n: 2}}, 200

      Process.sleep(1600)
      push(a, "w:lay", %{})
      assert_broadcast "w:lilies", %{lilies: [%{name: _}]}
      Process.sleep(1600)
      push(a, "w:lay", %{})
      assert_push "w:lay_refused", %{reason: "lily"}

      _c = join_world("ru-tally-c", w)
      assert_push "w:ruin", %{lilies: [_], tally: %{n: 1, two: 1}}
    end

    test "one pair alone (a wedge on one plate): counted, not as two pairs; the counts are the world's for good" do
      w = seed_copy()
      a = join_world("ru-solo-a", w)
      assert_push "welcome", %{id: ua}
      push(a, "ward", %{"kind" => "occupy", "ward" => "paired_hall", "plate" => "a", "on" => true})
      push(a, "ward", %{"kind" => "occupy", "ward" => "paired_hall", "plate" => "b", "on" => true})
      Process.sleep(120)
      push(a, "w:passed", %{})
      assert_broadcast "w:tally", %{n: 1, two: 0, by: [^ua]}
    end
  end
end

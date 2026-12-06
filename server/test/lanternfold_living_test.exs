defmodule Server.LanternfoldLivingTest do
  @moduledoc """
  LANTERNFOLD's "living by the lantern" (docs/worlds/lanternfold.md), read from the committed seed: the world's own
  items and offcuts, tonight's bill (a kit daily find, one part a day, in turn), the hook's projection (held to the
  client's vectors), then the channel on a copy of the real world: the cliff keeping a shadow for everyone (and telling
  a newcomer), cutting a cut-out at the puppeteer's cart, and holding one up to the great lantern, one at a time.
  """
  use Server.ChannelCase, async: false
  alias Server.{DayClock, Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Lanternfold

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "lanternfold" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "lf-#{System.unique_integer([:positive])}",
        name: "Lanternfold copy",
        display_types: ["2d"],
        version: 1,
        spec: %{"core" => core(), "profiles" => %{"2d" => %{}}}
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

  defp prop(id), do: Enum.find(core()["props"], &(&1["id"] == id))["position"]

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    Server.Harvest.reset()
    Server.Lamps.reset()
    :ok
  end

  describe "the seed" do
    test "the world's own things, in Lanternfold's own range" do
      items = WorldItems.from_core(core())
      keys = Enum.map(items, & &1.key)
      assert keys == ~w(lf_offcut lf_playbill lf_cut_moth lf_cut_whale lf_cut_ship lf_cut_heron lf_cut_stag)
      assert Enum.all?(items, &(&1.id in 1180..1199))
      assert WorldItems.pickup_items(core()) |> Map.keys() == ["lf_offcut"]
      assert length(core()["pickups"]) >= 12
    end

    test "the hook is found by the world's name" do
      assert Server.WorldHook.for_core(core()) == Lanternfold
    end

    test "tonight's bill: a hidden daily find, one part a day in turn, each spot on the lit stage" do
      [bill] = core()["hangout"]["daily_finds"]
      assert bill["key"] == "lf_bill" and bill["show"] == "hidden" and bill["coins"] == 3
      plays = core()["lanternfold"]["bill"]["plays"]
      assert length(bill["spots"]) == length(plays)
      reveal = core()["secret"]["reveal"]
      lantern = List.to_tuple(reveal["lantern"])

      for {pl, spot} <- Enum.zip(plays, bill["spots"]) do
        p = Lanternfold.project(reveal["face"], lantern, List.to_tuple(spot))
        assert p.ok and p.on_face
        assert abs(p.x - pl["x"]) < 0.5 and abs(p.s - pl["s"]) < 0.01
      end

      days = for d <- 20_000..20_003, do: DayClock.pick(d, length(plays), bill["rule"])
      assert Enum.sort(List.flatten(days)) == [0, 1, 2, 3]
    end

    test "the projection: the client's vectors (tests/test_lf_stage.gd)" do
      face = %{"x0" => -190.0, "x1" => 190.0, "base_y" => -960.0, "height" => 112.0}

      for {gx, gy, ok, x, s} <- [
            {0.0, -885.0, true, 0.0, 2.0},
            {7.0, -885.0, true, 14.0, 2.0},
            {-36.0, -878.0, true, -79.41, 2.2059},
            {40.0, -935.0, true, 48.0, 1.2},
            {0.0, -800.0, false, 0.0, 0.0},
            {0.0, -795.0, false, 0.0, 0.0},
            {0.0, -970.0, false, 0.0, 0.0}
          ] do
        p = Lanternfold.project(face, {0, -810}, {gx, gy})
        assert p.ok == ok

        if ok do
          assert abs(p.x - x) < 0.05
          assert abs(p.s - s) < 0.001
        end
      end
    end
  end

  describe "the channel" do
    test "the cliff keeps a shadow for everyone, and tells a newcomer" do
      w = seed_copy()
      s = join_world("lf-keep-1", w)
      assert_push "welcome", %{id: uid}
      assert_push "w:stage", %{kept: [], slide: nil}

      stand(s, -900, 600)
      push(s, "w:keep", %{"pf" => -1, "sp" => "fox", "cx" => 30, "cs" => 2.0, "cf" => 1})
      assert_push "w:keep_refused", %{reason: "away"}
      Process.sleep(450)

      stand(s, 7, -885)
      push(s, "w:keep", %{"pf" => -1, "sp" => "fox", "cx" => 9999, "cs" => 2.0, "cf" => 1})
      assert_broadcast "w:kept", %{by: ^uid, x: x, s: sc, f: -1, sp: "fox", cx: cx, cf: 1, left_ms: left}
      assert abs(x - 14.0) < 0.1 and abs(sc - 2.0) < 0.01
      assert cx == 190.0
      assert left > 60_000

      Process.sleep(450)
      push(s, "w:keep", %{"pf" => 1})
      assert_push "w:keep_refused", %{reason: "too_soon"}

      t = join_world("lf-keep-2", w)
      assert_push "w:stage", %{kept: [%{by: ^uid, sp: "fox", f: -1, left_ms: l2}]}
      assert l2 > 60_000
      leave(t)
    end

    test "cut a cut-out at the cart, then hold it up to the lantern: one shadow at a time" do
      w = seed_copy()
      s = join_world("lf-cut-1", w)
      assert_push "welcome", %{id: uid}
      cart = prop("puppeteer_cart")

      stand(s, cart)
      push(s, "w:cut", %{})
      assert_push "w:cut_refused", %{reason: "need"}

      {:ok, _} = Economy.grant_stack(uid, 1180, 4)
      Process.sleep(450)
      stand(s, 0, 600)
      push(s, "w:cut", %{})
      assert_push "w:cut_refused", %{reason: "away"}

      Process.sleep(450)
      stand(s, cart)
      push(s, "w:cut", %{})
      assert_push "w:cut_ok", %{item: shape}
      assert shape in ~w(lf_cut_moth lf_cut_whale lf_cut_ship lf_cut_heron lf_cut_stag)
      assert Economy.owned_quantity(uid, 1180) == 1
      ids = WorldItems.ids([shape])
      assert Economy.owned_quantity(uid, ids[shape]) == 1

      # hold it up: away, then by the lantern (kept, not used up), then busy for anyone else
      Process.sleep(450)
      push(s, "w:hold_up", %{"item" => shape})
      assert_push "w:hold_refused", %{reason: "away"}
      Process.sleep(450)
      stand(s, 0, -790)
      push(s, "w:hold_up", %{"item" => "lf_cut_nothing"})
      assert_push "w:hold_refused", %{reason: "none"}
      Process.sleep(450)
      push(s, "w:hold_up", %{"item" => shape})
      assert_broadcast "w:slide", %{item: ^shape, by: ^uid, left_ms: left}
      assert left > 10_000
      assert Economy.owned_quantity(uid, ids[shape]) == 1

      Process.sleep(450)
      push(s, "w:hold_up", %{"item" => shape})
      assert_push "w:hold_refused", %{reason: "busy"}

      t = join_world("lf-cut-2", w)
      assert_push "w:stage", %{slide: %{item: ^shape, by: ^uid}}
      leave(t)
    end

    test "tonight's part pays once a day, standing by the stage" do
      w = seed_copy()
      s = join_world("lf-bill-1", w)
      assert_push "welcome", %{id: uid}
      [bill] = core()["hangout"]["daily_finds"]
      [today] = DayClock.pick(DayClock.today(), length(bill["spots"]), bill["rule"])
      spot = Enum.at(bill["spots"], today)
      before = Economy.balance(uid, "coins")

      stand(s, -1100, 900)
      push(s, "daily_find", %{"key" => "lf_bill", "spot" => today})
      assert_push "daily_find_refused", %{reason: "away"}
      Process.sleep(1100)

      stand(s, Enum.at(spot, 0), Enum.at(spot, 1) + 40)
      push(s, "daily_find", %{"key" => "lf_bill", "spot" => today})
      assert_push "daily_find_ok", %{key: "lf_bill", coins: 3, item: "lf_playbill", balance: bal}
      assert bal == before + 3
      assert Economy.owned_quantity(uid, 1181) == 1
    end
  end
end

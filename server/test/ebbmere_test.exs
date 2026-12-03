defmodule Server.EbbmereTest do
  @moduledoc """
  EBBMERE's living on the flats (docs/worlds/ebbmere.md): the committed seed's `ebbmere` block and none of the world
  kit's furniture, the hook's pure rules (held to the same vectors as the client's EbbAlmanac), then the channel on a
  copy of the real world with the shared clock shifted to chosen moments of the tide: build a castle (and see it refused
  on wet sand, or where one stands), launch a boat at high water (and not at low), and find something rare in a pool
  (paid once a day).
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, Lamps, Tide, UserSocket, Worlds}
  alias Server.Worlds.Ebbmere

  @p 360_000

  defp core do
    {_slug, core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "ebbmere" end)
    core
  end

  defp seed_copy do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "ebb-#{System.unique_integer([:positive])}",
        name: "Ebbmere copy",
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

  # Make the hook's clock read `phase` of the way through tide `cycle`.
  defp at_tide(cycle, phase) do
    target = cycle * @p + round(phase * @p)
    Application.put_env(:server, Ebbmere, shift_ms: target - System.system_time(:millisecond))
  end

  defp this_cycle, do: Integer.floor_div(System.system_time(:millisecond), @p)

  setup do
    Lamps.reset()
    on_exit(fn -> Application.delete_env(:server, Ebbmere) end)
    :ok
  end

  describe "the seed" do
    test "the flats are the tide's own: no fire, chimes, lamps, garden, finds or items" do
      c = core()
      for k <- ["items", "pickups", "hangout"], do: refute(Map.has_key?(c, k), k)
      assert Lamps.lamp_types(c) == []
      e = c["ebbmere"]
      assert length(e["castles"]["spots"]) == 12
      elevs = Enum.map(e["castles"]["spots"], & &1["elev"])
      assert elevs == Enum.sort(elevs, :desc)
      assert length(e["pools"]["list"]) == 15
      assert e["pools"]["coins"] in 3..5
      assert e["boats"]["slip"]["elev"] > 0.6
      assert Server.WorldHook.for_core(c) == Ebbmere
    end
  end

  describe "the pure rules" do
    test "hash01 and pool_rare: the client's vectors" do
      assert_in_delta Ebbmere.hash01(0, 0, 0), 0.7247953778132796, 1.0e-12
      assert_in_delta Ebbmere.hash01(4_900_000, 3, 11), 0.8493152398150414, 1.0e-12
      assert_in_delta Ebbmere.hash01(12345, 7, 13), 0.5940203764475882, 1.0e-12
      assert_in_delta Ebbmere.hash01(-5, 2, 11), 0.03227620082907379, 1.0e-12

      assert Enum.map(0..14, &Ebbmere.pool_rare(4_900_000, &1, 0.2, 4)) ==
               [-1, -1, -1, -1, -1, 3, -1, -1, -1, -1, 1, -1, -1, 3, -1]
    end

    test "wash_ms: how long until the rising water reaches the sand" do
      t = core()["tide"]
      assert Ebbmere.wash_ms(t, 0.80, 0) == nil
      assert Ebbmere.wash_ms(t, 0.60, 0) == 0
      assert_in_delta Ebbmere.wash_ms(t, 0.54, div(@p, 2)), 90_000, 5
      assert Ebbmere.wash_ms(t, 0.74, div(@p, 2)) > Ebbmere.wash_ms(t, 0.40, div(@p, 2))
      left = Ebbmere.wash_ms(t, 0.40, div(@p, 2))
      assert_in_delta Tide.level(t, div(@p, 2) + left), 0.40, 0.002
    end
  end

  describe "the channel" do
    test "a castle on the Building Sands, for everyone until the water reaches it" do
      w = seed_copy()
      s = join_world("ebb-c", w)
      assert_push "w:flats", %{castles: [], boats: []}
      assert_push "welcome", %{id: uid}
      spots = core()["ebbmere"]["castles"]["spots"]
      [x, y] = hd(spots)["at"]
      low = length(spots) - 1
      at_tide(this_cycle(), 0.5)

      push(s, "w:castle_build", %{"spot" => 0})
      assert_push "w:castle_refused", %{reason: "away"}
      stand(s, x, y + 10)
      push(s, "w:castle_build", %{"spot" => 0, "moat" => true})
      assert_broadcast "w:castle", %{spot: 0, left_ms: left, moat: true, by: ^uid}
      assert_push "w:castle", %{spot: 0}
      assert left > 100_000 and left < 200_000
      Process.sleep(520)
      push(s, "w:castle_build", %{"spot" => 0})
      assert_push "w:castle_refused", %{reason: "standing"}

      # at high water the low sand is under the sea
      at_tide(this_cycle(), 0.02)
      [lx, ly] = Enum.at(spots, low)["at"]
      Process.sleep(520)
      stand(s, lx, ly + 10)
      push(s, "w:castle_build", %{"spot" => low})
      assert_push "w:castle_refused", %{reason: "wet"}

      _s2 = join_world("ebb-c2", w)
      assert_push "w:flats", %{castles: [%{spot: 0, moat: true, left_ms: l2}]}
      assert l2 > 0 and l2 <= left
    end

    test "a boat at the slipway: only at high water, one a tide" do
      w = seed_copy()
      s = join_world("ebb-b", w)
      assert_push "welcome", %{id: uid}
      slip = core()["ebbmere"]["boats"]["slip"]["at"]
      stand(s, slip)
      at_tide(this_cycle(), 0.5)
      push(s, "w:boat_launch", %{})
      assert_push "w:boat_refused", %{reason: "low"}
      at_tide(this_cycle(), 0.97)
      push(s, "w:boat_launch", %{})
      assert_broadcast "w:boat", %{id: ^uid, at: at}
      assert_push "w:boat", %{}
      assert is_integer(at)
      Process.sleep(520)
      push(s, "w:boat_launch", %{})
      assert_push "w:boat_refused", %{reason: "already"}

      _s2 = join_world("ebb-b2", w)
      assert_push "w:flats", %{boats: [%{id: ^uid, at: at2}]}
      assert abs(at2 - at) < 2_000
    end

    test "something rare in a tide pool: a few coins, once a UTC day" do
      cfg = core()["ebbmere"]["pools"]
      n = length(cfg["rare"])
      chance = cfg["rare_chance"]

      {cycle, i} =
        Enum.find_value((this_cycle() + 3)..(this_cycle() + 60), fn c ->
          rare = Enum.find(0..14, &(Ebbmere.pool_rare(c, &1, chance, n) >= 0))
          plain = Enum.find(0..14, &(Ebbmere.pool_rare(c, &1, chance, n) < 0))
          if rare && plain, do: {c, rare}
        end)

      none = Enum.find(0..14, &(Ebbmere.pool_rare(cycle, &1, chance, n) < 0))
      at_tide(cycle, 0.5)

      w = seed_copy()
      s = join_world("ebb-p", w)
      assert_push "welcome", %{id: uid}
      before = Economy.balance(uid, "coins")

      stand(s, Enum.at(cfg["list"], none)["at"])
      push(s, "w:pool_look", %{"pool" => none})
      assert_push "w:pool_refused", %{reason: "none"}

      Process.sleep(520)
      stand(s, Enum.at(cfg["list"], i)["at"])
      push(s, "w:pool_look", %{"pool" => i})
      assert_push "w:pool_ok", %{pool: ^i, coins: coins, balance: bal, rare: rare}
      assert coins == cfg["coins"] and bal == before + coins and rare in cfg["rare"]
      Process.sleep(520)
      push(s, "w:pool_look", %{"pool" => i})
      assert_push "w:pool_refused", %{reason: "given"}

      # at high water every pool is the sea's
      at_tide(cycle + 1, 0.0)
      Process.sleep(520)
      push(s, "w:pool_look", %{"pool" => i})
      assert_push "w:pool_refused", %{reason: "covered"}
    end
  end
end

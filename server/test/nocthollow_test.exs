defmodule Server.NocthollowTest do
  @moduledoc """
  LIVING IN NOCTHOLLOW (docs/worlds/nocthollow.md), read from the committed seed: the planet's one item, its plain
  benches and no Dozewood furniture; STARFALL's pure rule (`Server.Worlds.Nocthollow.star_at/2`, held to the client's
  vectors in tests/test_nh_sky.gd); then the channel on a copy of the real world, taking a fallen star: refused when
  it's gone out or you're not by it, paid once a UTC day.
  """
  use Server.ChannelCase, async: false
  alias Server.{Economy, UserSocket, WorldItems, Worlds}
  alias Server.Worlds.Nocthollow

  @bright %{"occasional" => %{"every" => 6, "salt" => 17}}
  @spots [[-1050, -520], [-1250, -1250], [-950, 1250], [1000, -450], [1750, -1150], [900, 1350], [350, -1000],
          [-380, 720], [1850, 1250], [1850, 100]]
  @mere [[120, -282], [-436, -566], [436, -646], [-204, -936]]
  # [unix_ms, n, since_ms, lying, mere, spot]: the SAME vectors as the client's (keep them equal)
  @vectors [
    [1_796_256_001_000, 4_989_600, 1000, true, false, 4],
    [1_796_256_359_000, 4_989_600, 359_000, false, false, 4],
    [1_796_256_361_000, 4_989_601, 1000, true, false, 3],
    [1_796_259_899_999, 4_989_610, 299_999, true, false, 0],
    [1_796_259_900_000, 4_989_610, 300_000, false, false, 0],
    [1_796_522_405_000, 4_990_340, 5000, true, true, 1],
    [1_796_342_399_000, 4_989_839, 359_000, false, false, 3]
  ]

  defp core do
    {"nocthollow", core} = Enum.find(Server.Seeds.seed_cores(), fn {slug, _} -> slug == "nocthollow" end)
    core
  end

  defp cfg, do: %{"period_s" => 360, "lie_s" => 300, "salt" => 31, "bright" => @bright, "spots" => @spots, "mere_spots" => @mere}

  defp seed_world do
    world_id = Ecto.UUID.generate()

    {:ok, _} =
      Worlds.upsert(%{
        world_id: world_id,
        slug: "nh-#{System.unique_integer([:positive])}",
        name: "Nocthollow",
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

  defp stand(s, [x, y]) do
    push(s, "state", %{"p" => [x, y], "pf" => [0, 1], "c" => [x + 15, y], "cl" => [0, 1]})
    Process.sleep(40)
  end

  # Set the stars' clock to `unix_ms` (from now, for the rest of the test).
  defp clock_at(unix_ms) do
    Application.put_env(:server, :nocthollow_clock_shift_ms, unix_ms - System.system_time(:millisecond))
  end

  setup do
    WorldItems.seed(WorldItems.from_core(core()))
    on_exit(fn -> Application.delete_env(:server, :nocthollow_clock_shift_ms) end)
    :ok
  end

  describe "the seed" do
    test "its one item, in its own id range" do
      items = WorldItems.from_core(core())
      assert Enum.map(items, & &1.key) == ["nh_stardust"]
      assert Enum.all?(items, &(&1.id in 1260..1279))
      assert WorldItems.pickup_items(core()) == %{}
      assert {:ok, _} = WorldItems.check_unique(Server.Seeds.seed_cores())
    end

    test "plain benches, the director's own block, and none of Dozewood's furniture" do
      c = core()
      assert Enum.map(c["seats"], & &1["id"]) == ~w(nh_landing_bench nh_mere_bench nh_rise_bench)
      refute Map.has_key?(c, "hangout")
      refute Map.has_key?(c, "pickups")
      nh = c["nh"]
      assert Map.keys(nh) |> Enum.sort() == ~w(answer bright brush far remember snails starfall)
      star = nh["starfall"]
      assert star["spots"] == @spots and star["mere_spots"] == @mere and star["bright"] == @bright
      assert star["period_s"] == 360 and star["lie_s"] == 300 and star["salt"] == 31
      assert star["coins"] == 3 and star["item"] == "nh_stardust"
      assert Server.WorldHook.registry()["nocthollow"] == Nocthollow
    end
  end

  describe "starfall" do
    test "the client's vectors" do
      for [ms, n, since, lying, mere, spot] <- @vectors do
        s = Nocthollow.star_at(ms, cfg())
        assert {s.n, s.since_ms, s.lying, s.mere, s.spot} == {n, since, lying, mere, spot}, "at #{ms}"
      end

      assert Nocthollow.star_at(1_796_256_001_000, cfg()).pos == {1750, -1150}
      assert Nocthollow.star_at(1_796_522_405_000, cfg()).pos == {-436, -566}
    end

    test "every place has its turn in ten falls, and a star lies five minutes of six" do
      base = 4_989_600 * 360_000
      spots = for k <- 0..9, into: MapSet.new(), do: Nocthollow.star_at(base + k * 360_000 + 1000, cfg()).spot
      assert MapSet.size(spots) == 10
      assert Enum.count(0..359, fn k -> Nocthollow.star_at(base + k * 1000, cfg()).lying end) == 300
      assert Nocthollow.star_at(base, %{"period_s" => 360}).spot == -1
    end

    test "take the star while it lies: refused when gone or away, paid once a day" do
      world_id = seed_world()
      s = join_world("nh-star-#{System.unique_integer([:positive])}", world_id)
      uid = s.assigns.user_id
      star = Nocthollow.star_at(1_796_256_010_000, cfg())

      clock_at(1_796_256_350_000)
      stand(s, [1750, -1150])
      push(s, "w:star_gift", %{})
      assert_push "w:star_gift_refused", %{reason: "gone"}
      Process.sleep(900)

      clock_at(1_796_256_010_000)
      stand(s, [0, 1150])
      push(s, "w:star_gift", %{})
      assert_push "w:star_gift_refused", %{reason: "away"}
      Process.sleep(900)

      {x, y} = star.pos
      before = Economy.balance(uid, "coins")
      stand(s, [x + 20, y])
      push(s, "w:star_gift", %{})
      assert_push "w:star_gift_ok", %{coins: 3, item: "nh_stardust", balance: bal}
      assert bal == before + 3
      assert_push "inventory", %{items: [_ | _]}
      assert Economy.owned_quantity(uid, 1260) == 1

      push(s, "w:star_gift", %{})
      assert_push "w:star_gift_refused", %{reason: "too_soon"}
      Process.sleep(900)

      # the next star, the same UTC day: today's is had
      clock_at(1_796_256_370_000)
      {x2, y2} = Nocthollow.star_at(1_796_256_370_000, cfg()).pos
      stand(s, [x2, y2])
      push(s, "w:star_gift", %{})
      assert_push "w:star_gift_refused", %{reason: "given"}
    end
  end
end

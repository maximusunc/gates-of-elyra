defmodule Server.FurnishTest do
  @moduledoc """
  Furnishing your house (Server.Furnish): a piece is in one place only (the bag or a spot), an older house keeps the
  plain set it had without anybody gaining or losing by it, a new one starts empty, and the great tank and the glass
  garden hold what they should.
  """
  use Server.DataCase, async: false
  alias Server.{Accounts, Catalog, Economy, Furnish, Homes, HomeWorld, House, Tank}

  setup do
    Server.Fishing.seed_definitions()
    Server.Harvest.seed_definitions()
    Catalog.seed_definitions()
    :ok
  end

  defp user do
    {:ok, a} = Accounts.resolve_token("furnish-#{System.unique_integer([:positive])}")
    a.user_id
  end

  defp id(key), do: Catalog.id(key)
  defp has(uid, key), do: Economy.owned_quantity(uid, id(key))
  defp give(uid, key, n \\ 1), do: {:ok, _} = Economy.grant_stack(uid, id(key), n)
  defp built(uid, extra \\ %{"placed" => %{}}), do: Homes.set_house(uid, Map.merge(%{"started_at" => House.now() - 10_000_000}, extra))
  defp placed(uid), do: Homes.get(uid).house["placed"]
  defp bag(uid), do: Economy.inventory_summary(uid) |> Enum.map(&{&1.item_def_id, &1.quantity}) |> Enum.sort()

  test "every piece of furniture fits some spot, and every spot takes something" do
    fits = for i <- Catalog.items(), i["category"] == "furniture", uniq: true, do: i["attrs"]["fits"]
    spot_fits = Furnish.spots() |> Enum.map(& &1["fits"]) |> Enum.uniq()
    assert Enum.sort(fits) == Enum.sort(spot_fits)

    for s <- Furnish.spots(), key = s["legacy"] do
      assert Catalog.get(key)["attrs"]["fits"] == s["fits"], s["id"]
    end
  end

  test "a commissioned house starts empty" do
    uid = user()
    {:ok, _} = Economy.grant_currency(uid, "coins", House.coin_cost(), txn_type: "reward", context: %{"source" => "test"})
    {:ok, _} = Economy.grant_stack(uid, Server.Harvest.wood_id(), House.wood_cost())
    assert {:ok, _} = House.commission(uid)
    assert placed(uid) == %{}
    Furnish.ensure(uid)
    assert placed(uid) == %{}
  end

  test "an older house keeps the plain set where it stood, once, and nobody gains or loses a piece" do
    uid = user()
    built(uid, %{})
    give(uid, "home_bed")
    before = bag(uid)

    assert :ok = Furnish.ensure(uid)
    first = placed(uid)
    assert map_size(first) == Enum.count(Furnish.spots(), & &1["legacy"])
    assert first["bed"] == id("home_bed")
    assert :ok = Furnish.ensure(uid)
    HomeWorld.definition(uid)
    assert placed(uid) == first
    assert bag(uid) == before

    # the plain bed is theirs: taken out it goes in the bag, and can go back
    assert {:ok, _} = Furnish.place(uid, "bed", nil)
    assert has(uid, "home_bed") == 2
    assert {:ok, _} = Furnish.place(uid, "bed", id("home_bed"))
    assert has(uid, "home_bed") == 1
  end

  test "an older house's first change writes the plain set down first" do
    uid = user()
    built(uid, %{})
    assert {:ok, house} = Furnish.place(uid, "bed", nil)
    refute Map.has_key?(house["placed"], "bed")
    assert house["placed"]["living_couch"] == id("home_couch")
    assert has(uid, "home_bed") == 1
  end

  test "placing takes it from the bag, swapping gives the old one back, repeats do nothing" do
    uid = user()
    built(uid)
    give(uid, "bed_oak")
    give(uid, "bed_canopy")

    assert {:ok, _} = Furnish.place(uid, "bed", id("bed_oak"))
    assert has(uid, "bed_oak") == 0
    assert {:ok, _} = Furnish.place(uid, "bed", id("bed_oak"))
    assert has(uid, "bed_oak") == 0
    assert {:ok, _} = Furnish.place(uid, "bed", id("bed_canopy"))
    assert {has(uid, "bed_oak"), has(uid, "bed_canopy")} == {1, 0}
    assert {:ok, _} = Furnish.place(uid, "bed", nil)
    assert {:ok, _} = Furnish.place(uid, "bed", nil)
    assert {has(uid, "bed_oak"), has(uid, "bed_canopy")} == {1, 1}
    assert placed(uid) == %{}
  end

  test "one piece can't stand in two places" do
    uid = user()
    built(uid)
    give(uid, "home_plant")
    assert {:ok, _} = Furnish.place(uid, "kitchen_plant", id("home_plant"))
    assert {:error, :not_enough} = Furnish.place(uid, "living_plant", id("home_plant"))
    assert Map.keys(placed(uid)) == ["kitchen_plant"]
  end

  test "refused: not theirs, doesn't fit, no such spot, no house, still being built" do
    uid = user()
    assert {:error, :no_house} = Furnish.place(uid, "bed", nil)
    Homes.set_house(uid, %{"started_at" => House.now(), "placed" => %{}})
    give(uid, "bed_oak")
    assert {:error, :building} = Furnish.place(uid, "bed", id("bed_oak"))
    built(uid)
    assert {:error, :not_enough} = Furnish.place(uid, "bed", id("bed_painted"))
    assert {:error, :doesnt_fit} = Furnish.place(uid, "living_couch", id("bed_oak"))
    assert {:error, :doesnt_fit} = Furnish.place(uid, "bed", 999_999)
    assert {:error, :no_spot} = Furnish.place(uid, "attic", id("bed_oak"))
    assert has(uid, "bed_oak") == 1
    assert placed(uid) == %{}
  end

  test "a great tank holds six, and can't be taken out while more than three are in it" do
    uid = user()
    built(uid)
    give(uid, "tank_big")
    {:ok, _} = Economy.grant_stack(uid, 221, 6)
    for _ <- 1..3, do: assert({:ok, _} = Tank.put(uid, 221))
    assert {:error, :full} = Tank.put(uid, 221)

    assert {:ok, _} = Furnish.place(uid, "tank", id("tank_big"))
    assert length(Tank.contents(uid)) == 3
    for _ <- 1..3, do: assert({:ok, _} = Tank.put(uid, 221))
    assert {:error, :full} = Tank.put(uid, 221)
    assert {:error, :too_many_fish} = Furnish.place(uid, "tank", nil)
    assert has(uid, "tank_big") == 0

    for _ <- 1..3, do: assert({:ok, _} = Tank.take(uid, 0))
    assert {:ok, _} = Furnish.place(uid, "tank", nil)
    assert {has(uid, "tank_big"), length(Tank.contents(uid)), Economy.owned_quantity(uid, 221)} == {1, 3, 3}
  end

  test "the glass garden holds three rare wings, and keeps its place while they're in it" do
    uid = user()
    built(uid)
    assert {:error, :no_garden} = Furnish.put_wing(uid, id("wing_moonlace"))
    give(uid, "glass_garden")
    give(uid, "wing_moonlace", 4)
    give(uid, "home_bed")
    assert {:ok, _} = Furnish.place(uid, "glass_garden", id("glass_garden"))
    assert {:error, :not_wing} = Furnish.put_wing(uid, id("home_bed"))
    assert {:error, :not_enough} = Furnish.put_wing(uid, id("wing_sungold"))
    for _ <- 1..3, do: assert({:ok, _} = Furnish.put_wing(uid, id("wing_moonlace")))
    assert {:error, :full} = Furnish.put_wing(uid, id("wing_moonlace"))
    assert has(uid, "wing_moonlace") == 1
    assert {:error, :not_empty} = Furnish.place(uid, "glass_garden", nil)
    assert {:error, :no_wing} = Furnish.take_wing(uid, 3)
    for _ <- 1..3, do: assert({:ok, _} = Furnish.take_wing(uid, 0))
    assert has(uid, "wing_moonlace") == 4
    assert {:ok, _} = Furnish.place(uid, "glass_garden", nil)
    assert has(uid, "glass_garden") == 1
  end

  test "saving something else about a home leaves what's furnished alone" do
    uid = user()
    built(uid)
    give(uid, "bed_oak")
    {:ok, _} = Furnish.place(uid, "bed", id("bed_oak"))
    Homes.set_resident(uid, %{"companion_form" => "fox"})
    Homes.set_closed(uid, true)
    assert placed(uid) == %{"bed" => id("bed_oak")}
  end
end

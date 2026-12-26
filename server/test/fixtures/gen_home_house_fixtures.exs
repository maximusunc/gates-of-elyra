# Writes the client's house test fixtures (gates-of-elyra/tests/world_fixtures/home_house_*.json) with the real
# Server.HomeWorld, for a home that has found EVERY world's secret and whose companion has chosen 7 keepsakes:
# so the house's display plinths are all taken and its curio shelves are full, the way a long-time player's is.
#   cd server && mix run --no-start test/fixtures/gen_home_house_fixtures.exs
seeds = Path.wildcard("priv/world_seeds/*.json")

cards =
  for f <- Enum.sort(seeds),
      s = Jason.decode!(File.read!(f))["secret"],
      s != nil do
    {s["id"], %{"qualities" => s["qualities"] || [], "keepsake" => s["keepsake"], "together" => false}}
  end

keepsakes = cards |> Enum.take(7) |> Enum.map(&elem(&1, 0))
now = Server.House.now()

# One being built, one with the carpenter's whole plain set, one newly built and empty, and two furnished from the
# shops, quite differently.
ids = fn m -> Map.new(m, fn {spot, key} -> {spot, Server.Catalog.id(key)} end) end
wings = fn keys -> Enum.map(keys, &Server.Catalog.id/1) end

plain =
  ids.(%{
    "kitchen_table" => "home_table", "kitchen_chairs" => "home_chairs", "kitchen_rug" => "home_rug",
    "kitchen_plant" => "home_plant", "kitchen_window" => "home_curtains", "living_couch" => "home_couch",
    "living_armchairs" => "home_armchairs", "living_coffee_table" => "home_coffee_table", "living_bookshelf" =>
    "home_bookshelf", "living_rug" => "home_rug", "living_lamp" => "home_lamp", "living_plant" => "home_plant",
    "living_wall_left" => "home_painting", "living_wall_right" => "home_painting", "bed" => "home_bed",
    "bedroom_nightstands" => "home_nightstands", "bedroom_wardrobe" => "home_wardrobe", "bedroom_rug" =>
    "home_rug", "bedroom_plant" => "home_plant", "bedroom_wall" => "home_painting", "bedroom_window" =>
    "home_curtains"
  })

warm =
  ids.(%{
    "bed" => "bed_oak", "bedroom_nightstands" => "nightstands_drum", "bedroom_wardrobe" => "wardrobe_carved",
    "bedroom_rug" => "rug_meadow", "bedroom_lamp" => "lamp_paper", "bedroom_plant" => "pot_tree",
    "bedroom_window" => "curtains_rust", "bedroom_wall" => "mirror_round", "glass_garden" => "glass_garden",
    "living_couch" => "couch_moss", "living_armchairs" => "armchairs_wing", "living_coffee_table" => "coffee_table_tile",
    "living_bookshelf" => "bookshelf_tall", "living_rug" => "rug_sun", "living_lamp" => "lamp_brass",
    "living_plant" => "vase_tall", "living_wall_left" => "wall_hanging", "living_wall_right" => "mirror_round",
    "tank" => "tank_big", "kitchen_table" => "table_round", "kitchen_chairs" => "chairs_painted",
    "kitchen_rug" => "rug_river", "kitchen_window" => "glass_rose", "kitchen_counter" => "tea_set",
    "kitchen_lamp" => "lamp_shell", "kitchen_plant" => "mended_pot",
    "garden_1" => "planter_sunflowers", "garden_2" => "planter_tulips", "garden_3" => "herb_barrel", "garden_4" => "birdbath"
  })

cool =
  ids.(%{
    "bed" => "bed_canopy", "bedroom_nightstands" => "home_nightstands", "bedroom_wardrobe" => "home_wardrobe",
    "bedroom_rug" => "rug_stars", "bedroom_lamp" => "lamp_gem", "bedroom_plant_door" => "vase_painted",
    "bedroom_window" => "glass_sea", "bedroom_wall" => "wall_hanging",
    "living_couch" => "home_couch", "living_coffee_table" => "coffee_table_tile", "living_rug" => "rug_river",
    "living_lamp" => "lamp_gem", "living_plant" => "vase_painted", "living_wall_right" => "home_painting",
    "kitchen_table" => "home_table", "kitchen_chairs" => "home_chairs", "kitchen_rug" => "rug_sun",
    "kitchen_window" => "curtains_blue", "garden_2" => "birdbath", "garden_3" => "planter_tulips"
  })


houses = [
  {"home_house_building", now - 60_000, %{}, []},
  {"home_house_built", now - 3_600_000, %{"placed" => plain}, []},
  {"home_house_empty", now - 3_600_000, %{"placed" => %{}}, []},
  {"home_house_warm", now - 3_600_000, %{"placed" => warm, "wings" => wings.(~w(wing_moonlace wing_sungold wing_glasswing))}, [221, 222, 223, 221, 222]},
  {"home_house_cool", now - 3_600_000, %{"placed" => cool}, []}
]

for {name, started, extra, fish} <- houses do
  tank = Enum.map(fish, fn id -> %{item_def_id: id, key: "rare", name: "a rare fish", color: Enum.at([[0.95, 0.6, 0.3], [0.5, 0.7, 0.95], [0.8, 0.5, 0.9]], rem(id, 3))} end)

  core =
    Server.HomeWorld.build_core(Server.HomeWorld.template(), %{
      spots: 7,
      keepsakes: keepsakes,
      cards: cards,
      owner_id: "owner-under-test",
      owner_name: "Tester",
      tank: tank,
      house: Map.put(extra, "started_at", started),
      now: now
    })

  File.write!("../gates-of-elyra/tests/world_fixtures/#{name}.json", Jason.encode!(core, pretty: true))
  IO.puts("#{name}: #{length(cards)} finds, #{length(keepsakes)} keepsakes")
end

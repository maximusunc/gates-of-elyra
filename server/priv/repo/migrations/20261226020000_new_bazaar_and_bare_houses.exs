defmodule Server.Repo.Migrations.NewBazaarAndBareHouses do
  @moduledoc """
  The new Bazaar takes the old one's place (docs/worlds/bazaar.md), and every house is yours to furnish from bare
  (docs/shops-kit.md):

    * the trial world the new Bazaar was built in goes, and anyone last seen there, or in the old Bazaar (its places
      are somewhere else now), wakes in the Vale instead (`Server.Whereabouts`);
    * a house from before furnishing was given the carpenter's plain set: those pieces go,
      and anything else its owner has stood in it stays where it is.
  """
  use Ecto.Migration

  @trial "20202020-2020-2020-2020-202020202020"
  @bazaar "33333333-3333-3333-3333-333333333333"
  @plain "2150, 2151, 2152, 2153, 2154, 2155, 2156, 2157, 2158, 2159, 2160, 2161, 2162, 2163"

  def up do
    execute("DELETE FROM player_locations WHERE world_id IN ('#{@trial}', '#{@bazaar}')")
    execute("DELETE FROM world_definitions WHERE world_id = '#{@trial}'")

    execute("""
    UPDATE homes
    SET house = jsonb_set(house, '{placed}', COALESCE(
      (SELECT jsonb_object_agg(e.spot, e.item) FROM jsonb_each(COALESCE(house->'placed', '{}'::jsonb)) AS e(spot, item)
       WHERE (e.item)::text::int NOT IN (#{@plain})), '{}'::jsonb))
    WHERE house->>'started_at' IS NOT NULL
    """)
  end

  def down, do: :ok
end

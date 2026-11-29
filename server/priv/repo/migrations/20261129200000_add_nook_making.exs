defmodule Server.Repo.Migrations.AddNookMaking do
  @moduledoc """
  Your Nook's activities (Dozewood, "Nook activities, as built"; Server.NookActivities, Server.NookWood): what a player
  has made sitting in their nook in this world (`made`: piece key -> how many), what's still on the needles or the
  knife (`wip`: piece key -> ms of work done), and what they've put on show in their nook (`show`: piece keys).
  """
  use Ecto.Migration

  def change do
    alter table(:nooks) do
      add :made, :map, null: false, default: %{}
      add :wip, :map, null: false, default: %{}
      add :show, {:array, :text}, null: false, default: []
    end
  end
end

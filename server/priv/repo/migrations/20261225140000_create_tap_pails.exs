defmodule Server.Repo.Migrations.CreateTapPails do
  @moduledoc """
  TAP AND PAIL (`Server.Items.TapPail`): the pails hung on big trees, so one is still there (and full) an hour later,
  whatever the server has done since. One pail to a tree; a player's count is kept in the rules. `hung_at` is unix ms.
  """
  use Ecto.Migration

  def change do
    create table(:tap_pails) do
      add :world_id, :text, null: false
      add :node, :text, null: false
      add :owner_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), null: false
      add :owner_name, :text, null: false
      add :gives, :text, null: false
      add :hung_at, :bigint, null: false
      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:tap_pails, [:world_id, :node])
    create index(:tap_pails, [:owner_id])
  end
end

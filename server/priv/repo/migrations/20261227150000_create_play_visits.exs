defmodule Server.Repo.Migrations.CreatePlayVisits do
  @moduledoc """
  When people play (`Server.PlayTime`), for the private dashboard (`Server.Dashboard`): one row per stay in a
  world. `last_at` moves on every minute while they're there; `ended_at` is set when they leave, and stays null
  if the server went down first. Sittings, play time and who's here now are all worked out from these rows.

  `accounts.play_seconds_before` is how long somebody had played before this table existed, as their companion
  counted it (`observations.play_seconds` in its save), copied once, here. The save belongs to the client, so
  only a sensible number is believed.
  """
  use Ecto.Migration

  def up do
    create table(:play_visits) do
      add :user_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), null: false
      add :world_id, :text, null: false
      add :started_at, :utc_datetime_usec, null: false
      add :last_at, :utc_datetime_usec, null: false
      add :ended_at, :utc_datetime_usec
    end

    create index(:play_visits, [:user_id, :started_at])
    create index(:play_visits, [:last_at])

    alter table(:accounts) do
      add :play_seconds_before, :bigint, null: false, default: 0
    end

    flush()

    execute """
    UPDATE accounts a
    SET play_seconds_before = round(least((c.data #>> '{observations,play_seconds}')::numeric, 36000000))
    FROM companions c
    WHERE c.user_id = a.user_id
      AND CASE WHEN jsonb_typeof(c.data #> '{observations,play_seconds}') = 'number'
               THEN (c.data #>> '{observations,play_seconds}')::numeric > 0
               ELSE false END
    """
  end

  def down do
    alter table(:accounts) do
      remove :play_seconds_before
    end

    drop table(:play_visits)
  end
end

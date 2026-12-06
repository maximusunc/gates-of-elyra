defmodule Server.Repo.Migrations.CreateEbBottles do
  @moduledoc """
  Ebbmere's MESSAGE BOTTLES (docs/worlds/ebbmere.md, `Server.Worlds.EbBottles`): the bottles players have sent out on
  the ebb, so a message outlives a server restart. A message is never typed: `parts` are indices into the spec's
  authored phrase lists and `doodle` one of its drawings, signed with the sender's generated name as it was then.

  A row is at sea until someone finds it (`found_by`, `found_name`, `found_at`), then waits until its sender has been
  told (`told`). The table is kept small: the world hook trims each world to the spec's `cap` rows, oldest first.
  `sent_cycle` is the tide it went out on (a bottle washes in only on a later one); `sent_day` the UTC day, for the
  daily limit. Times are unix ms.
  """
  use Ecto.Migration

  def change do
    create table(:eb_bottles) do
      add :world_id, :text, null: false
      add :sender_id, references(:accounts, column: :user_id, type: :uuid, on_delete: :delete_all), null: false
      add :sender_name, :text, null: false
      add :parts, {:array, :integer}, null: false
      add :doodle, :integer, null: false, default: 0
      add :sent_at, :bigint, null: false
      add :sent_cycle, :bigint, null: false
      add :sent_day, :integer, null: false
      add :found_by, references(:accounts, column: :user_id, type: :uuid, on_delete: :nilify_all)
      add :found_name, :text
      add :found_at, :bigint
      add :told, :boolean, null: false, default: false
      timestamps(type: :utc_datetime_usec)
    end

    create index(:eb_bottles, [:world_id, :found_by, :sent_cycle])
    create index(:eb_bottles, [:sender_id, :sent_day])
  end
end

defmodule Server.Worlds.EbBottles do
  @moduledoc """
  Ebbmere's MESSAGE BOTTLES, kept (docs/worlds/ebbmere.md): the store under the world hook's `bottle_send` and
  `bottle_take` (`Server.Worlds.Ebbmere`, which judges the tide, the place and the choices first). One row per bottle
  in the `eb_bottles` table, so a message outlives a server restart.

    * `send/6` puts a bottle out to sea in ONE transaction: the daily limit and how many of yours are still out are
      checked, an empty bottle is taken from your bag (ledgered, `bottle_send`), the row is written, and the world's
      table is trimmed to its cap (oldest rows dropped). Nothing is taken for a bottle that didn't go.
    * `take/5` gives a finder the OLDEST bottle at sea in this world that went out on an earlier tide, was not sent by
      them, and whose sender neither has blocked them nor been blocked by them (`Server.Friends`' blocks, both ways).
      Claimed with a guarded update, so two finders never get the same one. `nil` when the sea has none for them.
    * `news/2` is what a sender hears on coming back: who found their bottles since they were last told (the finder's
      generated name, never someone blocked either way), marked told once read out.
  """
  import Ecto.Query
  alias Server.{Block, Economy, Repo}
  alias Server.Worlds.EbBottle

  @doc """
  `user_id` (signing as `name`) sends a message (`parts`, `doodle`, already checked against the authored lists) out to
  sea in `world_id`. `opts`: `cycle` (the tide it goes out on), `now` (unix ms), `day` (UTC day), `per_day`, `at_sea`,
  `cap`, `item_id` (the empty bottle's item). `{:ok, row}` or `{:error, :today | :at_sea | :none | term}`.
  """
  @spec send(String.t(), Ecto.UUID.t(), String.t(), [integer()], integer(), map()) :: {:ok, map()} | {:error, term()}
  def send(world_id, user_id, name, parts, doodle, opts) do
    Repo.transaction(fn ->
      today =
        Repo.aggregate(from(b in EbBottle, where: b.sender_id == ^user_id and b.sent_day == ^opts.day), :count)

      at_sea =
        Repo.aggregate(
          from(b in EbBottle, where: b.world_id == ^world_id and b.sender_id == ^user_id and is_nil(b.found_by)),
          :count
        )

      cond do
        today >= opts.per_day -> Repo.rollback(:today)
        at_sea >= opts.at_sea -> Repo.rollback(:at_sea)
        true -> :ok
      end

      ledger = [txn_type: "bottle_send", context: %{"source" => "eb_bottle", "world" => "ebbmere"}]

      case Economy.consume(user_id, opts.item_id, 1, ledger) do
        {:ok, _left} -> :ok
        {:error, _} -> Repo.rollback(:none)
      end

      row =
        Repo.insert!(%EbBottle{
          world_id: world_id,
          sender_id: user_id,
          sender_name: name || "",
          parts: parts,
          doodle: doodle,
          sent_at: opts.now,
          sent_cycle: opts.cycle,
          sent_day: opts.day
        })

      trim(world_id, opts.cap)
      row
    end)
  end

  @doc """
  `user_id` (whose name is `name`) finds a bottle on the tide `cycle`: the oldest one at sea for them, or nil. A bottle
  washes in only on a tide after the one it went out on.
  """
  @spec take(String.t(), Ecto.UUID.t(), String.t(), integer(), integer()) :: map() | nil
  def take(world_id, user_id, name, cycle, now) do
    they_blocked = from(bl in Block, where: bl.blocked_id == ^user_id, select: bl.blocker_id)
    i_blocked = from(bl in Block, where: bl.blocker_id == ^user_id, select: bl.blocked_id)

    candidates =
      Repo.all(
        from(b in EbBottle,
          where:
            b.world_id == ^world_id and is_nil(b.found_by) and b.sender_id != ^user_id and b.sent_cycle < ^cycle and
              b.sender_id not in subquery(they_blocked) and b.sender_id not in subquery(i_blocked),
          order_by: [asc: b.sent_at, asc: b.id],
          limit: 5
        )
      )

    stamp = DateTime.utc_now()

    Enum.find_value(candidates, fn b ->
      {n, _} =
        Repo.update_all(from(x in EbBottle, where: x.id == ^b.id and is_nil(x.found_by)),
          set: [found_by: user_id, found_name: name || "", found_at: now, updated_at: stamp]
        )

      if n == 1, do: b
    end)
  end

  @doc "Who has found `user_id`'s bottles in `world_id` since they were last told (names, oldest first); marked told."
  @spec news(String.t(), Ecto.UUID.t()) :: [String.t()]
  def news(world_id, user_id) do
    they_blocked = from(bl in Block, where: bl.blocked_id == ^user_id, select: bl.blocker_id)
    i_blocked = from(bl in Block, where: bl.blocker_id == ^user_id, select: bl.blocked_id)
    mine = from(b in EbBottle, where: b.world_id == ^world_id and b.sender_id == ^user_id and not is_nil(b.found_by) and not b.told)

    rows =
      Repo.all(
        from(b in mine,
          where: b.found_by not in subquery(they_blocked) and b.found_by not in subquery(i_blocked),
          order_by: [asc: b.found_at, asc: b.id],
          select: b.found_name
        )
      )

    Repo.update_all(mine, set: [told: true, updated_at: DateTime.utc_now()])
    rows
  end

  @doc "How many bottles `world_id` holds (any state)."
  @spec count(String.t()) :: non_neg_integer()
  def count(world_id), do: Repo.aggregate(from(b in EbBottle, where: b.world_id == ^world_id), :count)

  # Keep the world's table at `cap` rows at most: the oldest go first.
  defp trim(world_id, cap) when is_integer(cap) and cap > 0 do
    old =
      from(b in EbBottle, where: b.world_id == ^world_id, order_by: [desc: b.id], offset: ^cap, select: b.id)
      |> Repo.all()

    if old != [], do: Repo.delete_all(from(b in EbBottle, where: b.id in ^old))
    :ok
  end

  defp trim(_world_id, _cap), do: :ok
end

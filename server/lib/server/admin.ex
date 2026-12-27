defmodule Server.Admin do
  @moduledoc """
  A few helpers for looking after a playtest from the server's console. On the packaged server:

      bin/server rpc 'Server.Admin.online()'
      bin/server rpc 'Server.Admin.find("Mossy Lantern")'      # a name, a friend code, or a player id
      bin/server rpc 'Server.Admin.grant_coins("K7M2QX", 50)'
      bin/server rpc 'Server.Admin.reconnect("Mossy Lantern")'
      bin/server rpc 'Server.Admin.unstick("Mossy Lantern")'
      bin/server rpc 'Server.Admin.rescue_code("Mossy Lantern")'       # they lost their device: a code to send them
      bin/server rpc 'Server.Admin.developer("Mossy Lantern", true)'   # let them use Developer mode
      bin/server rpc 'Server.Admin.rename("Mossy Lantern", "Max")'     # any name you like
      bin/server rpc 'Server.Admin.players()'                          # everyone there is, the least played first
      bin/server rpc 'Server.Admin.delete("Mossy Lantern")'            # shows who would go; add :forever to do it

  (In Docker: `docker compose exec relay server/bin/server rpc '...'`. In development: `iex -S mix phx.server`,
  then call them directly.) Each prints what it did and returns `:ok` or `{:error, reason}`.

  Players are named by their generated name ("Mossy Lantern"), their friend code ("K7M2QX") or their id.
  """
  import Ecto.Query
  alias Server.{Account, Accounts, Device, Discovery, Economy, Friends, LedgerEntry, Links, PlayerLocation, PlayVisit}
  alias Server.{Presence, Profiles, Repo, Whereabouts, WorldData, Worlds}

  @online_topic "online"

  @doc "Who is playing right now, and where they last were."
  @spec online() :: :ok
  def online do
    ids = Map.keys(Presence.list(@online_topic))
    names = Profiles.names(ids)

    rows =
      ids
      |> Enum.map(fn id -> {names[id], id, where(id)} end)
      |> Enum.sort()

    IO.puts("#{length(rows)} playing")
    Enum.each(rows, fn {name, id, where} -> IO.puts("  #{name}  (#{id})  #{where}") end)
    :ok
  end

  @doc "A player by name, friend code or id: their id, name, code, coins, where they last were, whether online."
  @spec find(String.t()) :: :ok | {:error, :not_found | :ambiguous}
  def find(who) do
    with {:ok, id} <- resolve(who) do
      profile = Profiles.ensure(id)
      online = Map.has_key?(Presence.list(@online_topic), id)

      IO.puts("""
      #{profile.name}  (#{id})
        friend code  #{profile.friend_code}
        coins        #{Economy.balance(id, "coins")}
        online       #{online}
        last seen in #{where(id)}
        developer    #{Accounts.developer?(id)}
      """)

      :ok
    end
    |> report()
  end

  @doc "Give a player `amount` coins (written to the ledger like any grant, marked as from an admin)."
  @spec grant_coins(String.t(), pos_integer()) :: :ok | {:error, term()}
  def grant_coins(who, amount) when is_integer(amount) and amount > 0 do
    with {:ok, id} <- resolve(who),
         {:ok, balance} <- Economy.grant_currency(id, "coins", amount, txn_type: "admin_grant") do
      IO.puts("Gave #{Profiles.name(id)} #{amount} coins; they have #{balance} now.")
      :ok
    end
    |> report()
  end

  @doc """
  Drop a player's connection. Their game reconnects by itself a moment later, which is the cure for a
  client that has stopped hearing the server.
  """
  @spec reconnect(String.t()) :: :ok | {:error, term()}
  def reconnect(who) do
    with {:ok, id} <- resolve(who) do
      Server.Endpoint.broadcast("user_socket:" <> id, "disconnect", %{})
      IO.puts("Dropped #{Profiles.name(id)}'s connection; their game will reconnect.")
      :ok
    end
    |> report()
  end

  @doc """
  Get a stuck player out: if they're playing, they're walked back to the Vale's Gateway at once (as when a
  home's owner sends a visitor home); either way, where they last stood is forgotten, so their next start
  begins in the Vale rather than in the spot they were stuck in.
  """
  @spec unstick(String.t()) :: :ok | {:error, term()}
  def unstick(who) do
    with {:ok, id} <- resolve(who) do
      Repo.delete_all(from(l in PlayerLocation, where: l.user_id == ^id))
      Friends.notify(id, :admin_to_gateway)
      IO.puts("Sent #{Profiles.name(id)} back to the Vale's Gateway (if playing), and cleared where they last stood.")
      :ok
    end
    |> report()
  end

  @doc """
  A player lost every device they play on and has no recovery words: a code, good for a day and for one
  device, that lets them back in as themselves. Send it to them; they type it on the welcome card ("Already have a
  companion?") or in Menu, Devices. Whoever uses it becomes that player, so be sure who's asking.
  """
  @spec rescue_code(String.t()) :: :ok | {:error, term()}
  def rescue_code(who) do
    with {:ok, id} <- resolve(who) do
      IO.puts("""
      A code for #{Profiles.name(id)}: #{Links.rescue_code(id)}
      Good for a day, on one device. It makes that device #{Profiles.name(id)}'s, so give it to nobody else.
      """)

      :ok
    end
    |> report()
  end

  @doc """
  Let a player use Developer mode (issue 205), or take it away. Straight away, if they're playing: the
  Developer row appears in their menu, or goes, and with it whatever they had switched on.
  """
  @spec developer(String.t(), boolean()) :: :ok | {:error, term()}
  def developer(who, allow \\ true) when is_boolean(allow) do
    with {:ok, id} <- resolve(who) do
      Repo.update_all(from(a in Account, where: a.user_id == ^id), set: [developer: allow])
      Friends.notify(id, {:account_changed})
      IO.puts("#{Profiles.name(id)} #{if allow, do: "can use Developer mode now.", else: "can't use Developer mode any more."}")
      :ok
    end
    |> report()
  end

  @doc """
  Give a player a name you choose, instead of two generated words. Straight away, if they're playing. (The menu's
  "New name" still gives them a generated one if they press it.)
  """
  @spec rename(String.t(), String.t()) :: :ok | {:error, term()}
  def rename(who, name) when is_binary(name) do
    with {:ok, id} <- resolve(who),
         before = Profiles.name(id),
         {:ok, name} <- Profiles.choose_name(id, name) do
      Friends.notify(id, {:renamed, name})
      Enum.each(Friends.friend_ids(id), &Friends.notify(&1, {:friends_changed}))
      IO.puts("#{before} is #{name} now.")
      :ok
    end
    |> report()
  end

  @doc "Everyone there is, one to a line, the least played first: for finding old test players to `delete/2`."
  @spec players() :: :ok
  def players do
    # (not the demo account every deploy makes again)
    demo = Server.Devices.hash_token(Server.Seeds.demo_token())
    demos = from(d in Device, where: d.token_hash == ^demo, select: d.user_id)
    rows = summaries(Repo.all(from(a in Account, where: a.user_id not in subquery(demos), select: a.user_id)))
    IO.puts("#{length(rows)} players")
    Enum.each(rows, &IO.puts("  " <> summary_line(&1)))
    :ok
  end

  @doc """
  Delete a player (or a list of them) and everything of theirs: companion, home, coins, things, friendships, devices, visits.
  There is no undo, so on its own this only shows who would go; say `:forever` to do it:

      Server.Admin.delete(["K7M2QX", "Quiet Fern"])
      Server.Admin.delete(["K7M2QX", "Quiet Fern"], :forever)

  All of them go or none do: nobody is deleted if one can't be found, or is playing. A deleted player's device
  isn't blocked; opened again, it starts as somebody new.

  What they had with players who stay is kept for those players: a trade stays in the ledger with nobody on the
  deleted side, so the other's coins still add up, and a find made together reads "a wanderer".
  """
  @spec delete(String.t() | [String.t()], :show | :forever) :: :ok | {:error, term()}
  def delete(who, really \\ :show) when really in [:show, :forever] do
    with {:ok, ids} <- resolve_all(List.wrap(who)),
         :ok <- nobody_playing(ids) do
      rows = summaries(ids)
      if really == :forever, do: delete_all!(ids)
      IO.puts(if really == :forever, do: "Deleted, for good:", else: "This would delete, for good:")
      Enum.each(rows, &IO.puts("  " <> summary_line(&1)))
      if really == :show, do: IO.puts("Nothing is deleted yet. Run it again with , :forever at the end to do it.")
      :ok
    end
    |> report()
  end

  defp resolve_all([]), do: {:error, :not_found}

  defp resolve_all(whos) do
    found = Enum.map(whos, &{&1, resolve(&1)})

    case for({who, {:error, reason}} <- found, do: {who, reason}) do
      [] -> {:ok, found |> Enum.map(fn {_, {:ok, id}} -> id end) |> Enum.uniq()}
      bad -> {:error, {:who, bad}}
    end
  end

  defp nobody_playing(ids) do
    online = Presence.list(@online_topic)

    case Enum.filter(ids, &Map.has_key?(online, &1)) do
      [] -> :ok
      playing -> {:error, {:playing, Enum.map(playing, &Profiles.name/1)}}
    end
  end

  # Almost everything of a player's goes with their account (the tables say `on_delete: :delete_all`). Not the ledger,
  # which is never otherwise touched: their own rows go, and one shared with somebody who stays only lets go of them.
  defp delete_all!(ids) do
    friends = ids |> Enum.flat_map(&Friends.friend_ids/1) |> Enum.uniq() |> Enum.reject(&(&1 in ids))

    {:ok, _} =
      Repo.transaction(fn ->
        Repo.delete_all(
          from(l in LedgerEntry,
            where: (l.from_user in ^ids or l.to_user in ^ids) and (is_nil(l.from_user) or l.from_user in ^ids) and
                     (is_nil(l.to_user) or l.to_user in ^ids)
          )
        )

        Repo.update_all(from(l in LedgerEntry, where: l.from_user in ^ids), set: [from_user: nil])
        Repo.update_all(from(l in LedgerEntry, where: l.to_user in ^ids), set: [to_user: nil])
        Repo.delete_all(from(d in WorldData, where: d.scope == "player" and d.owner_id in ^ids))
        Repo.delete_all(from(a in Account, where: a.user_id in ^ids))
      end)

    Enum.each(friends, &Friends.notify(&1, {:friends_changed}))
  end

  # What tells one player from another at a glance, the least played first (with what they'd played before visits were
  # recorded, as the dashboard counts it).
  defp summaries(ids) do
    seen = from(d in Device, group_by: d.user_id, select: %{user_id: d.user_id, at: max(d.last_seen_at)})
    found = from(d in Discovery, group_by: d.user_id, select: %{user_id: d.user_id, n: count()})

    played =
      from(v in PlayVisit,
        group_by: v.user_id,
        select: %{user_id: v.user_id, seconds: sum(fragment("extract(epoch from ? - ?)", v.last_at, v.started_at))}
      )

    Repo.all(
      from(a in Account,
        left_join: s in subquery(seen),
        on: s.user_id == a.user_id,
        left_join: f in subquery(found),
        on: f.user_id == a.user_id,
        left_join: p in subquery(played),
        on: p.user_id == a.user_id,
        where: a.user_id in ^ids,
        order_by: [asc: fragment("? + coalesce(?, 0)", a.play_seconds_before, p.seconds), asc: a.inserted_at],
        select: %{
          id: a.user_id,
          name: a.display_name,
          code: a.friend_code,
          joined: a.inserted_at,
          seen: s.at,
          secrets: coalesce(f.n, 0),
          minutes: type(fragment("(? + coalesce(?, 0)) / 60", a.play_seconds_before, p.seconds), :float)
        }
      )
    )
  end

  # (a player who never got as far as a name or a code is shown by their id)
  defp summary_line(p) do
    Enum.join(
      [
        String.pad_trailing(p.name || "(no name yet)", 20),
        String.pad_trailing(p.code || p.id, 6),
        "joined #{day(p.joined)}",
        "last seen #{day(p.seen)}",
        "played #{round(p.minutes)} min",
        "#{p.secrets} secrets"
      ],
      "  "
    )
  end

  defp day(nil), do: "never"
  defp day(at), do: at |> DateTime.to_date() |> Date.to_iso8601()

  @doc "The player id for a name, friend code or id, or an error."
  @spec resolve(String.t()) :: {:ok, Ecto.UUID.t()} | {:error, :not_found | :ambiguous}
  def resolve(who) when is_binary(who) do
    who = String.trim(who)

    cond do
      # (written out in full: any 16 letters, "Thistle Bluebell", would do for a raw id)
      byte_size(who) == 36 and Ecto.UUID.cast(who) != :error and Repo.get(Account, who) ->
        {:ok, who}

      id = Profiles.user_for_code(who) ->
        {:ok, id}

      true ->
        case Repo.all(from(a in Account, where: fragment("lower(?)", a.display_name) == ^String.downcase(who), select: a.user_id)) do
          [id] -> {:ok, id}
          [] -> {:error, :not_found}
          _ -> {:error, :ambiguous}
        end
    end
  end

  defp where(id) do
    case Whereabouts.recall(id) do
      nil -> "(nowhere yet)"
      %{world_id: "home:" <> owner} -> "#{Profiles.name(owner)}'s home"
      %{world_id: world_id} -> world_name(world_id)
    end
  end

  defp world_name(world_id) do
    case Worlds.get(world_id) do
      nil -> world_id
      definition -> definition.name
    end
  end

  defp report({:error, :not_found} = e), do: tap(e, fn _ -> IO.puts("No player by that name, code or id.") end)
  defp report({:error, :ambiguous} = e), do: tap(e, fn _ -> IO.puts("More than one player has that name; use their friend code.") end)
  defp report({:error, :bad_name} = e), do: tap(e, fn _ -> IO.puts("That can't be a name: up to 20 letters and numbers, with single spaces, hyphens, dots or apostrophes between.") end)
  defp report({:error, :taken} = e), do: tap(e, fn _ -> IO.puts("Somebody else has that name.") end)
  defp report({:error, {:playing, names}} = e), do: tap(e, fn _ -> IO.puts("Nobody was deleted: #{Enum.join(names, ", ")} is playing right now.") end)

  defp report({:error, {:who, bad}} = e) do
    IO.puts("Nobody was deleted:")
    Enum.each(bad, fn {who, why} -> IO.puts("  #{who}: #{if why == :ambiguous, do: "more than one player has that name; use their friend code", else: "no player by that name, code or id"}") end)
    e
  end

  defp report({:error, reason} = e), do: tap(e, fn _ -> IO.puts("Couldn't: #{inspect(reason)}") end)
  defp report(ok), do: ok
end

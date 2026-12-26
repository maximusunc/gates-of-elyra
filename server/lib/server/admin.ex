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

  (In Docker: `docker compose exec relay server/bin/server rpc '...'`. In development: `iex -S mix phx.server`,
  then call them directly.) Each prints what it did and returns `:ok` or `{:error, reason}`.

  Players are named by their generated name ("Mossy Lantern"), their friend code ("K7M2QX") or their id.
  """
  import Ecto.Query
  alias Server.{Account, Accounts, Economy, Friends, Links, PlayerLocation, Presence, Profiles, Repo, Whereabouts, Worlds}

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
  defp report({:error, reason} = e), do: tap(e, fn _ -> IO.puts("Couldn't: #{inspect(reason)}") end)
  defp report(ok), do: ok
end

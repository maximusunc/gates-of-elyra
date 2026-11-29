defmodule Server.NookWood do
  @moduledoc """
  The shared, persisted state of every world's NOOKS (Dozewood's "Your Nook"; the rules are `Server.Nooks`).

  One process keeps each world's claims in memory (`%{world_id => %{nook => claim}}`, loaded from the `nooks` table
  the first time a world is asked about) and serialises claiming, so two players can't take one nook at once. Every
  change is written to the table before it is kept here, so a nook survives a server restart.

  Lapsed claims (an owner who hasn't been to the world for 30 days, `Server.Nooks.release_ms/0`) are freed lazily:
  when a player joins the world (`visit/3`) or claims a nook. No sweep, no timer.
  """
  use GenServer
  require Logger
  import Ecto.Query, only: [from: 2]

  alias Server.{Nook, Nooks, Repo}

  # How stale an owner's `visited_at` may get before a visit writes it again (a visit a day is plenty for a
  # thirty-day rule).
  @visit_every_ms 3_600_000

  @doc false
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc """
  `user_id` (named `name`) has come to `world_id`: their nook (if any) is marked visited and given their current name,
  and lapsed nooks are freed. `{views, changed}`: every claim as the client sees it, and whether anything others can
  see changed (a nook freed, an owner's new name), so the caller can tell everyone.
  """
  @spec visit(String.t(), Ecto.UUID.t(), String.t()) :: {[map()], boolean()}
  def visit(world_id, user_id, name), do: GenServer.call(__MODULE__, {:visit, world_id, user_id, name})

  @doc "Every claim in `world_id` (lapsed ones freed first), as the client sees them."
  @spec snapshot(String.t()) :: [map()]
  def snapshot(world_id), do: GenServer.call(__MODULE__, {:snapshot, world_id})

  @doc """
  `user_id` claims nook `i` of `world_id` (whose nooks are `cfg`). `{:ok, claim_view, released}` (`released`: the nook
  they let go of, or nil) or `{:error, :taken | :yours | term}`.
  """
  @spec claim(String.t(), map(), non_neg_integer(), Ecto.UUID.t(), String.t()) ::
          {:ok, map(), integer() | nil} | {:error, term()}
  def claim(world_id, cfg, i, user_id, name),
    do: GenServer.call(__MODULE__, {:claim, world_id, cfg, i, user_id, name})

  @doc """
  `user_id` rearranges their nook `i` (`asked`: slot -> choice, checked against `cfg`; `shelf`: what stands on its
  shelf). `{:ok, claim_view}` or `{:error, :not_yours | :bad | term}`.
  """
  @spec arrange(String.t(), map(), non_neg_integer(), Ecto.UUID.t(), map(), map() | nil | :keep) ::
          {:ok, map()} | {:error, term()}
  def arrange(world_id, cfg, i, user_id, asked, shelf),
    do: GenServer.call(__MODULE__, {:arrange, world_id, cfg, i, user_id, asked, shelf})

  @doc "Forget every world held in memory (tests: the table is rolled back under them)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  @impl true
  def init(nil), do: {:ok, %{}}

  @impl true
  def handle_call({:visit, world_id, user_id, name}, _from, worlds) do
    now = now()
    {claims, freed, worlds} = load_pruned(worlds, world_id, now)

    {claims, renamed} =
      case Nooks.owned_by(claims, user_id) do
        nil ->
          {claims, false}

        i ->
          c = claims[i]
          renamed = is_binary(name) and name != "" and name != c.name

          if renamed or Nooks.stale_visit?(c, now, @visit_every_ms) do
            c = %{c | visited: now, name: if(renamed, do: name, else: c.name)}
            safely(fn -> update_row(world_id, i, visited_at: now, name: c.name) end)
            {Map.put(claims, i, c), renamed}
          else
            {claims, false}
          end
      end

    {:reply, {Nooks.views(claims), renamed or freed != []}, Map.put(worlds, world_id, claims)}
  end

  def handle_call({:snapshot, world_id}, _from, worlds) do
    {claims, _freed, worlds} = load_pruned(worlds, world_id, now())
    {:reply, Nooks.views(claims), worlds}
  end

  def handle_call({:claim, world_id, cfg, i, user_id, name}, _from, worlds) do
    now = now()
    {claims, _freed, worlds} = load_pruned(worlds, world_id, now)

    case Nooks.claim(cfg, claims, i, user_id, name, now, Nooks.release_ms()) do
      {:ok, claims, released, row} ->
        case write_claim(world_id, row, released) do
          :ok -> {:reply, {:ok, Nooks.view(row), released}, Map.put(worlds, world_id, claims)}
          {:error, reason} -> {:reply, {:error, reason}, worlds}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, worlds}
    end
  end

  def handle_call({:arrange, world_id, cfg, i, user_id, asked, shelf}, _from, worlds) do
    {claims, _freed, worlds} = load_pruned(worlds, world_id, now())

    with %{by: ^user_id} = c <- Map.get(claims, i) || {:error, :not_yours},
         {:ok, arrangement} <- Nooks.arrange(cfg, asked, c.arrangement),
         c = %{c | arrangement: arrangement, shelf: if(shelf == :keep, do: c.shelf, else: shelf)},
         :ok <- safely(fn -> update_row(world_id, i, arrangement: arrangement, shelf: c.shelf) end) do
      {:reply, {:ok, Nooks.view(c)}, Map.put(worlds, world_id, Map.put(claims, i, c))}
    else
      %{} -> {:reply, {:error, :not_yours}, worlds}
      {:error, reason} -> {:reply, {:error, reason}, worlds}
    end
  end

  def handle_call(:reset, _from, _worlds), do: {:reply, :ok, %{}}

  # A world's claims, loaded from the table the first time it's asked for, with any that have lapsed freed (here and
  # in the table). `{claims, freed_indices, worlds}`.
  defp load_pruned(worlds, world_id, now) do
    claims =
      case Map.fetch(worlds, world_id) do
        {:ok, claims} -> claims
        :error -> load(world_id)
      end

    {kept, freed} = Nooks.prune(claims, now, Nooks.release_ms())

    if freed != [] do
      safely(fn -> Repo.delete_all(from(n in Nook, where: n.world_id == ^world_id and n.nook in ^freed)) end)
    end

    {kept, freed, Map.put(worlds, world_id, kept)}
  end

  defp load(world_id) do
    from(n in Nook, where: n.world_id == ^world_id)
    |> Repo.all()
    |> Map.new(fn n ->
      {n.nook,
       %{
         nook: n.nook,
         by: n.user_id,
         name: n.name,
         arrangement: n.arrangement || %{},
         shelf: n.shelf,
         visited: n.visited_at
       }}
    end)
  end

  # A claim written, and the old nook it lets go of deleted, in one transaction.
  defp write_claim(world_id, row, released) do
    Repo.transaction(fn ->
      Repo.delete_all(from(n in Nook, where: n.world_id == ^world_id and n.user_id == ^row.by))

      %Nook{
        world_id: world_id,
        nook: row.nook,
        user_id: row.by,
        name: row.name,
        arrangement: row.arrangement,
        shelf: nil,
        visited_at: row.visited
      }
      |> Repo.insert!(
        on_conflict: {:replace, [:user_id, :name, :arrangement, :shelf, :visited_at, :updated_at]},
        conflict_target: [:world_id, :nook]
      )

      released
    end)
    |> case do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp update_row(world_id, i, fields) do
    from(n in Nook, where: n.world_id == ^world_id and n.nook == ^i)
    |> Repo.update_all(set: fields ++ [updated_at: DateTime.utc_now()])

    :ok
  end

  defp safely(fun) do
    try do
      fun.()
      :ok
    rescue
      e ->
        Logger.warning("nooks: #{Exception.message(e)}")
        {:error, :store}
    end
  end

  defp now, do: System.system_time(:millisecond)
end

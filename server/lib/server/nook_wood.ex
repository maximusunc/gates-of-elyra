defmodule Server.NookWood do
  @moduledoc """
  The shared state of every world's NOOKS (Dozewood's "Your Nook"; the rules are `Server.Nooks`).

  One process keeps each world's claims in memory (`%{world_id => %{nook => claim}}`) and serialises claiming, so two
  players can't take one nook at once.

  A claim lasts while its owner is in the world, plus `Server.Nooks.grace_ms/0` (3 minutes) after they leave
  (the owner's decision, 2026-11-29: "a shared space, and people can be courteous"). Each world channel that joins
  calls `visit/3` from its own process, which this one MONITORS: when a player's last session in that world goes
  (another world, the game closed, a dropped connection, a crash: the monitor sees them all), their grace starts; a
  join by them in that world before it ends cancels it; when it ends, the nook is freed and everyone in the world is
  told (`nooks`, `freed`). Before freeing, Presence is asked once more (a session this process lost track of, say
  after it restarted, keeps the claim and is asked again a grace later). An owner can also let it go at once
  (`release/2`).

  The `nooks` table holds one row per world and PLAYER: the nook they hold (or nil) and how they last arranged one
  there, so claiming any nook again lays it out the same way, and a claim survives a restart. On boot every stored
  claim is given a fresh grace (nobody is here yet), so a claim whose owner doesn't come back is freed 3 minutes later.
  """
  use GenServer
  require Logger
  import Ecto.Query, only: [from: 2]

  alias Server.{Nook, NookActivities, Nooks, Repo}

  @doc false
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc """
  `user_id` (named `name`) has come to `world_id`, from the calling channel process (watched, so their leaving is
  noticed). Any grace on their nook is cancelled, and it is given their current name. `{views, changed}`: every claim as
  the client sees it, and whether anything others can see changed (an owner's new name).
  """
  @spec visit(String.t(), Ecto.UUID.t(), String.t()) :: {[map()], boolean()}
  def visit(world_id, user_id, name), do: GenServer.call(__MODULE__, {:visit, world_id, user_id, name})

  @doc "Every claim in `world_id`, as the client sees them."
  @spec snapshot(String.t()) :: [map()]
  def snapshot(world_id), do: GenServer.call(__MODULE__, {:snapshot, world_id})

  @doc """
  `user_id` claims nook `i` of `world_id` (whose nooks are `cfg`), laid out as they last had one here. `{:ok,
  claim_view, released}` (`released`: the nook they let go of, or nil) or `{:error, :taken | :yours | term}`.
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

  @doc "`user_id` lets their nook in `world_id` go: `{:ok, nook}` or `{:error, :none}`."
  @spec release(String.t(), Ecto.UUID.t()) :: {:ok, integer()} | {:error, :none}
  def release(world_id, user_id), do: GenServer.call(__MODULE__, {:release, world_id, user_id})

  @doc """
  What `user_id` has made in `world_id` and what's half-made (Your Nook's activities): `%{made, wip}` (piece key -> how
  many; piece key -> ms done).
  """
  @spec mine(String.t(), Ecto.UUID.t()) :: map()
  def mine(world_id, user_id), do: GenServer.call(__MODULE__, {:mine, world_id, user_id})

  @doc """
  `user_id` works at a piece in their nook (knitting, whittling; `crafts` is `Server.NookActivities.crafts/1`): `act`
  "start" (or carry on with) piece `key`, "stop" (whatever is running; its time kept), or "finish" it (honoured once
  its time is in). `{:ok, %{made, wip, on, done_ms}}` (plus `made_key` on a finish), or `{:error, :no_nook | :bad |
  :not_working}` / `{:error, :not_yet, left_ms}`.
  """
  @spec work(String.t(), map(), Ecto.UUID.t(), String.t(), term()) :: {:ok, map()} | {:error, term()} | {:error, term(), integer()}
  def work(world_id, crafts, user_id, act, key),
    do: GenServer.call(__MODULE__, {:work, world_id, crafts, user_id, act, key})

  @doc "`user_id` puts `keys` (things they've made) on show in their nook: `{:ok, claim_view}` or `{:error, :no_nook | :bad}`."
  @spec show(String.t(), map(), Ecto.UUID.t(), term()) :: {:ok, map()} | {:error, term()}
  def show(world_id, crafts, user_id, keys), do: GenServer.call(__MODULE__, {:show, world_id, crafts, user_id, keys})

  @doc "Free every nook whose grace is over now (tests; the timer does this on its own)."
  def sweep, do: GenServer.call(__MODULE__, :sweep_now)

  @doc "Forget everything held in memory and load the table afresh (tests: the table is rolled back under them)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  # ── the process ──

  @impl true
  def init(nil), do: {:ok, fresh(), {:continue, :load}}

  @impl true
  def handle_continue(:load, st), do: {:noreply, load_all(st)}

  @impl true
  def handle_call({:visit, world_id, user_id, name}, {pid, _tag}, st) do
    st = load_all(st)
    key = {world_id, user_id}

    st =
      if Nooks.here?(st.away, key) and pid in Map.get(st.away.here, key, []) do
        st
      else
        ref = Process.monitor(pid)
        %{st | monitors: Map.put(st.monitors, ref, {key, pid})}
      end

    st = %{st | away: Nooks.arrive(st.away, key, pid)}
    claims = claims(st, world_id)

    {claims, renamed} =
      case Nooks.owned_by(claims, user_id) do
        nil ->
          {claims, false}

        i ->
          c = claims[i]

          if is_binary(name) and name != "" and name != c.name do
            safely(fn -> update_row(world_id, user_id, name: name) end)
            {Map.put(claims, i, %{c | name: name}), true}
          else
            {claims, false}
          end
      end

    {:reply, {Nooks.views(claims), renamed}, put_claims(st, world_id, claims)}
  end

  def handle_call({:snapshot, world_id}, _from, st) do
    st = load_all(st)
    {:reply, Nooks.views(claims(st, world_id)), st}
  end

  def handle_call({:claim, world_id, cfg, i, user_id, name}, _from, st) do
    st = load_all(st)
    {remembered, st} = remembered(st, world_id, user_id)

    # (what was on show comes back too, as long as it's still theirs)
    remembered =
      remembered &&
        Map.update(remembered, :show, [], &NookActivities.keep_show(Map.get(remembered, :made, %{}), &1, 4))

    case Nooks.claim(cfg, claims(st, world_id), i, user_id, name, remembered) do
      {:ok, claims, released, row} ->
        case write_claim(world_id, row) do
          :ok ->
            st = st |> put_claims(world_id, claims) |> remember(world_id, user_id, row)
            {:reply, {:ok, Nooks.view(row), released}, st}

          {:error, reason} ->
            {:reply, {:error, reason}, st}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, st}
    end
  end

  def handle_call({:arrange, world_id, cfg, i, user_id, asked, shelf}, _from, st) do
    st = load_all(st)
    claims = claims(st, world_id)

    with %{by: ^user_id} = c <- Map.get(claims, i) || {:error, :not_yours},
         {:ok, arrangement} <- Nooks.arrange(cfg, asked, c.arrangement),
         c = %{c | arrangement: arrangement, shelf: if(shelf == :keep, do: c.shelf, else: shelf)},
         :ok <- safely(fn -> update_row(world_id, user_id, arrangement: arrangement, shelf: c.shelf) end) do
      st = st |> put_claims(world_id, Map.put(claims, i, c)) |> remember(world_id, user_id, c)
      {:reply, {:ok, Nooks.view(c)}, st}
    else
      %{} -> {:reply, {:error, :not_yours}, st}
      {:error, reason} -> {:reply, {:error, reason}, st}
    end
  end

  def handle_call({:release, world_id, user_id}, _from, st) do
    st = load_all(st)

    case free(st, world_id, user_id) do
      {nil, st} -> {:reply, {:error, :none}, st}
      {i, st} -> {:reply, {:ok, i}, st}
    end
  end

  def handle_call({:mine, world_id, user_id}, _from, st) do
    st = load_all(st)
    {p, st} = remembered(st, world_id, user_id)
    {:reply, %{made: Map.get(p || %{}, :made, %{}), wip: Map.get(p || %{}, :wip, %{})}, st}
  end

  def handle_call({:work, world_id, crafts, user_id, act, key}, _from, st) do
    st = load_all(st)
    k = {world_id, user_id}

    if Nooks.owned_by(claims(st, world_id), user_id) == nil and act != "stop" do
      {:reply, {:error, :no_nook}, st}
    else
      {p, st} = remembered(st, world_id, user_id)
      p = p || %{}
      wip = Map.get(p, :wip, %{})
      made = Map.get(p, :made, %{})
      running = Map.get(st.running, k)
      now = now()

      case act do
        "start" ->
          case NookActivities.start(crafts, wip, running, key, now) do
            {:ok, wip, run} ->
              st = put_making(st, world_id, user_id, %{wip: wip}) |> put_running(k, Map.put(run, :crafts, crafts))
              {:reply, {:ok, work_view(crafts, made, wip, run, now)}, st}

            {:error, reason} ->
              {:reply, {:error, reason}, st}
          end

        "stop" ->
          wip = NookActivities.stop(crafts, wip, running, now)
          st = if running, do: put_making(st, world_id, user_id, %{wip: wip}), else: st
          {:reply, {:ok, work_view(crafts, made, wip, nil, now)}, put_running(st, k, nil)}

        "finish" ->
          case NookActivities.finish(crafts, wip, running, made, key, now) do
            {:ok, wip, made} ->
              st = put_making(st, world_id, user_id, %{wip: wip, made: made}) |> put_running(k, nil)
              {put_out, claim, st} = put_out(st, world_id, user_id, crafts, made, key)
              view = Map.merge(work_view(crafts, made, wip, nil, now), %{made_key: key, put_out: put_out, claim: claim})
              {:reply, {:ok, view}, st}

            err ->
              {:reply, err, st}
          end

        _ ->
          {:reply, {:error, :bad}, st}
      end
    end
  end

  def handle_call({:show, world_id, crafts, user_id, keys}, _from, st) do
    st = load_all(st)
    claims = claims(st, world_id)

    with i when is_integer(i) <- Nooks.owned_by(claims, user_id) || {:error, :no_nook},
         {p, st} = remembered(st, world_id, user_id),
         {:ok, keys} <- NookActivities.show(Map.get(p || %{}, :made, %{}), keys, (crafts || %{spots: 0}).spots),
         :ok <- safely(fn -> update_row(world_id, user_id, show: keys) end) do
      c = Map.put(claims[i], :show, keys)
      st = st |> put_claims(world_id, Map.put(claims, i, c)) |> remember(world_id, user_id, c)
      {:reply, {:ok, Nooks.view(c)}, st}
    else
      {:error, reason} -> {:reply, {:error, reason}, st}
    end
  end

  def handle_call(:sweep_now, _from, st), do: {:reply, :ok, sweep(st)}

  def handle_call(:reset, _from, st) do
    Enum.each(Map.keys(st.monitors), &Process.demonitor(&1, [:flush]))
    {:reply, :ok, load_all(fresh())}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, _reason}, st) do
    case Map.pop(st.monitors, ref) do
      {nil, _} ->
        {:noreply, st}

      {{{world_id, user_id} = key, pid}, monitors} ->
        owns? = Nooks.owned_by(claims(st, world_id), user_id) != nil
        {away, deadline} = Nooks.depart(st.away, key, pid, owns?, now(), Nooks.grace_ms())
        st = %{st | monitors: monitors, away: away} |> stop_running(key)
        if deadline, do: arm(deadline)
        {:noreply, st}
    end
  end

  def handle_info(:sweep, st), do: {:noreply, sweep(st)}
  def handle_info(_msg, st), do: {:noreply, st}

  # ── inside ──

  defp fresh, do: %{worlds: %{}, prefs: %{}, away: Nooks.away_new(), monitors: %{}, running: %{}, loaded: false}

  defp claims(st, world_id), do: Map.get(st.worlds, world_id, %{})
  defp put_claims(st, world_id, claims), do: %{st | worlds: Map.put(st.worlds, world_id, claims)}

  defp remember(st, world_id, user_id, c) do
    p = %{arrangement: c.arrangement, shelf: c.shelf, show: Map.get(c, :show, [])}
    %{st | prefs: Map.update(st.prefs, {world_id, user_id}, p, &Map.merge(&1, p))}
  end

  # A piece just finished goes out by the door by itself, if there's room and one like it isn't out already:
  # `{key, claim_view, st}`, or `{nil, nil, st}`.
  defp put_out(st, world_id, user_id, crafts, made, key) do
    claims = claims(st, world_id)

    with i when is_integer(i) <- Nooks.owned_by(claims, user_id),
         show = Map.get(claims[i], :show) || [],
         false <- key in show,
         {:ok, keys} <- NookActivities.show(made, show ++ [key], crafts.spots),
         :ok <- safely(fn -> update_row(world_id, user_id, show: keys) end) do
      c = Map.put(claims[i], :show, keys)
      {key, Nooks.view(c), st |> put_claims(world_id, Map.put(claims, i, c)) |> remember(world_id, user_id, c)}
    else
      _ -> {nil, nil, st}
    end
  end

  # What's made and half-made changed (`fields`: made, wip): in memory and the table.
  defp put_making(st, world_id, user_id, fields) do
    safely(fn -> update_row(world_id, user_id, Map.to_list(fields)) end)
    %{st | prefs: Map.update(st.prefs, {world_id, user_id}, fields, &Map.merge(&1, fields))}
  end

  defp put_running(st, key, nil), do: %{st | running: Map.delete(st.running, key)}
  defp put_running(st, key, run), do: %{st | running: Map.put(st.running, key, run)}

  # A player's session went: whatever they were working at stops (its time kept, written to the table).
  defp stop_running(st, {world_id, user_id} = key) do
    case Map.get(st.running, key) do
      nil ->
        st

      run ->
        crafts = Map.get(run, :crafts)
        {p, st} = remembered(st, world_id, user_id)
        wip = NookActivities.stop(crafts, Map.get(p || %{}, :wip, %{}), run, now())
        st |> put_making(world_id, user_id, %{wip: wip}) |> put_running(key, nil)
    end
  end

  defp work_view(crafts, made, wip, run, now) do
    on = if run, do: run.key, else: nil

    %{
      made: made,
      wip: wip,
      on: on,
      done_ms: if(on, do: NookActivities.done_ms(crafts, wip, run, on, now), else: 0),
      need_ms: if(on, do: NookActivities.need_ms(crafts, on), else: 0)
    }
  end

  # How `user_id` last had a nook in `world_id` (in memory, else their row in the table), or nil.
  defp remembered(st, world_id, user_id) do
    case Map.fetch(st.prefs, {world_id, user_id}) do
      {:ok, p} ->
        {p, st}

      :error ->
        p =
          try do
            case Repo.one(from(n in Nook, where: n.world_id == ^world_id and n.user_id == ^user_id)) do
              %Nook{} = n -> row_prefs(n)
              nil -> nil
            end
          rescue
            _ -> nil
          end

        {p, if(p, do: %{st | prefs: Map.put(st.prefs, {world_id, user_id}, p)}, else: st)}
    end
  end

  # Every graced nook whose time is up is freed (unless Presence says its owner is in the world after all: then it's
  # asked again a grace later), and the world is told.
  defp sweep(st) do
    now = now()
    {over, away} = Nooks.due(st.away, now)
    st = %{st | away: away}

    st =
      Enum.reduce(over, st, fn {world_id, user_id} = key, st ->
        if present?(world_id, user_id) do
          %{st | away: Nooks.start_grace(st.away, key, now, Nooks.grace_ms())}
        else
          {_i, st} = free(st, world_id, user_id)
          st
        end
      end)

    if d = Nooks.next_deadline(st.away), do: arm(d)
    st
  end

  # Let `user_id`'s nook in `world_id` go (in memory and the table, keeping how it was arranged), and tell the world.
  defp free(st, world_id, user_id) do
    case Nooks.release(claims(st, world_id), user_id) do
      {_claims, nil} ->
        {nil, st}

      {claims, i} ->
        safely(fn -> update_row(world_id, user_id, nook: nil) end)
        announce(world_id, i)
        st = put_claims(st, world_id, claims)
        {i, %{st | away: %{st.away | graces: Map.delete(st.away.graces, {world_id, user_id})}}}
    end
  end

  defp announce(world_id, i) do
    try do
      Server.Endpoint.broadcast("world:" <> world_id, "nooks", %{full: false, nooks: [], freed: [i]})
    rescue
      _ -> :ok
    end
  end

  defp present?(world_id, user_id) do
    try do
      Map.has_key?(Server.Presence.list("world:" <> world_id), user_id)
    rescue
      _ -> false
    catch
      :exit, _ -> false
    end
  end

  defp arm(deadline), do: Process.send_after(self(), :sweep, max(deadline - now(), 0) + 50)

  # Every stored claim, the first time anything is asked (and at boot). Each is given a fresh grace unless its owner is
  # already here (nobody is, at boot).
  defp load_all(%{loaded: true} = st), do: st

  defp load_all(st) do
    rows =
      try do
        {:ok, Repo.all(from(n in Nook, where: not is_nil(n.nook)))}
      rescue
        e ->
          Logger.warning("nooks: couldn't load claims: #{Exception.message(e)}")
          :error
      end

    case rows do
      :error ->
        st

      {:ok, rows} ->
        now = now()
        grace = Nooks.grace_ms()

        st =
          Enum.reduce(rows, %{st | loaded: true}, fn n, st ->
            claim = %{nook: n.nook, by: n.user_id, name: n.name, arrangement: n.arrangement || %{}, shelf: n.shelf,
                      show: n.show || []}
            claims = claims(st, n.world_id)

            if Map.has_key?(claims, n.nook) or Nooks.owned_by(claims, n.user_id) != nil do
              st
            else
              st
              |> put_claims(n.world_id, Map.put(claims, n.nook, claim))
              |> Map.update!(:prefs, &Map.put(&1, {n.world_id, n.user_id}, row_prefs(n)))
              |> Map.update!(:away, &Nooks.start_grace(&1, {n.world_id, n.user_id}, now, grace))
            end
          end)

        if d = Nooks.next_deadline(st.away), do: arm(d)
        st
    end
  end

  # A claim written: anyone else's row still naming this nook (a stale one) lets go of it, and ours names it, keeping
  # how it's arranged. One transaction.
  defp write_claim(world_id, row) do
    Repo.transaction(fn ->
      Repo.update_all(
        from(n in Nook, where: n.world_id == ^world_id and n.nook == ^row.nook and n.user_id != ^row.by),
        set: [nook: nil, updated_at: DateTime.utc_now()]
      )

      %Nook{
        world_id: world_id,
        nook: row.nook,
        user_id: row.by,
        name: row.name,
        arrangement: row.arrangement,
        shelf: row.shelf
      }
      |> Repo.insert!(
        on_conflict: {:replace, [:nook, :name, :arrangement, :shelf, :updated_at]},
        conflict_target: [:world_id, :user_id]
      )
    end)
    |> case do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  rescue
    e ->
      Logger.warning("nooks: #{Exception.message(e)}")
      {:error, :store}
  end

  defp row_prefs(%Nook{} = n),
    do: %{arrangement: n.arrangement || %{}, shelf: n.shelf, made: n.made || %{}, wip: n.wip || %{}, show: n.show || []}

  defp update_row(world_id, user_id, fields) do
    from(n in Nook, where: n.world_id == ^world_id and n.user_id == ^user_id)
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

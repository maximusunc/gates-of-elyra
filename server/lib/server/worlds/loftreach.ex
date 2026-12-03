defmodule Server.Worlds.Loftreach do
  @moduledoc """
  LOFTREACH's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/loftreach.md): the one thing
  up there the server must decide, read from the spec's `loftreach.clouds.find` block.

    * `cloud_gift` `%{spot: i}`: take the tuft of cloudwool that came down on the island the high clouds drew over
      today. Which island that is, is a pure function of the UTC day (the find's `rule`, `Server.DayClock`, the same
      rule the client's LrSky.cloud_today reads), so the server checks it is today's island, that you are standing by
      the tuft (its own last-known position), and the day's ledger row (one tuft a UTC day, a fixed correlation id).
      Whether your companion's bird really read the picture first is the client's to show (the tuft only appears on
      your screen after it has), like the other worlds' "standing at it" secrets.
      `cloud_gift_ok` `%{coins, item, count, balance}`; `cloud_gift_refused` `%{reason}`: "not_today", "away",
      "given", "no_find", "too_soon".
  """
  use Server.WorldHook, world: "loftreach"

  alias Server.DailyFinds

  @currency "coins"

  @doc "The cloud-tuft find from a spec's core (`loftreach.clouds.find`), parsed like a kit daily find, or nil."
  @spec cloud_find(map()) :: map() | nil
  def cloud_find(core) when is_map(core) do
    case get_in(core, ["loftreach", "clouds", "find"]) do
      f when is_map(f) ->
        %{"hangout" => %{"daily_finds" => [f]}} |> DailyFinds.config() |> List.first()

      _ ->
        nil
    end
  end

  def cloud_find(_core), do: nil

  @doc "The island the high clouds draw over on UTC `day` (an index into the find's spots), or -1."
  @spec cloud_island(map() | nil, integer()) :: integer()
  def cloud_island(nil, _day), do: -1

  def cloud_island(find, day) do
    case DailyFinds.today(find, day) do
      [i | _] -> i
      _ -> -1
    end
  end

  @impl true
  def handle("cloud_gift", %{"spot" => i}, ctx) when is_integer(i) do
    find = cloud_find(ctx.core)
    last = Map.get(ctx.state, :last_cloud)
    day = Server.DayClock.today()

    if DailyFinds.allow?(last, ctx.now) do
      state = Map.put(ctx.state, :last_cloud, ctx.now)

      case DailyFinds.judge(find, i, day, ctx.pos) do
        :ok ->
          cid = DailyFinds.correlation(ctx.user_id, ctx.world_id, find, day, i)

          case DailyFinds.claim(ctx.user_id, find, cid, @currency, %{
                 "world" => ctx.world_id,
                 "cloud" => i
               }) do
            {:ok, paid} ->
              [{:push, "cloud_gift_ok", paid}, :inventory, {:state, state}]

            {:error, :given} ->
              [{:push, "cloud_gift_refused", %{reason: "given"}}, {:state, state}]

            {:error, _} ->
              [{:push, "cloud_gift_refused", %{reason: "no_find"}}, {:state, state}]
          end

        {:error, reason} ->
          [{:push, "cloud_gift_refused", %{reason: reason}}, {:state, state}]
      end
    else
      [{:push, "cloud_gift_refused", %{reason: "too_soon"}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []
end

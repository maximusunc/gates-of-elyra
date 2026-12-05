defmodule Server.Worlds.Glintwold do
  @moduledoc """
  GLINTWOLD's own server hook (docs/worlds/glintwold.md; docs/world-kit.md, "Your own world director"): the parts of
  living in the turning light that take and give things, or that everyone shares. All of it is read from the spec's
  `glintwold` block, and judged on the same turning light every screen draws: `quarter_at/2` is the twin of the
  client's GwAlmanac.quarter_at (over FacetLight), held to the same vectors. (The stone's sliver pays through the kit's
  daily find, `gw_sliver`, so it needs nothing here.)

    * `cut`: at the cutter's stone with a rough shard, the light cuts it: one rough shard taken, one glint given, in
      one transaction, its colour the quarter of the sky the light stands in at this moment by the server's clock
      (gold from the north-west, teal north-east, rose south-east, violet south-west). Pushes `cut_ok`
      `%{item, quarter}` then the bag; refusals `cut_refused` `%{reason}` ("away", "need", "too_soon").
    * `set` `%{setting, item}`: set one of your glints in a free setting on the Turning Floor's rim. The glint is used
      up (a sink) and the setting holds it for everyone for `settings.life_s`. Broadcasts `glint_set`
      `%{setting, color, by, name, left_ms, life_ms}`; refusals `set_refused` `%{setting, reason}` ("no_setting",
      "away", "taken", "none", "too_soon").
    * on joining: `settings` `%{set: [%{setting, color, by, name, left_ms, life_ms}]}`, what the rim holds now.

  The set glints are kept in `Server.Lamps`' table, a plain "this id, warm until then" store per world (as Ebbmere
  keeps its sandcastles there): `gw_set:<setting>:<color>:<by>:<name>`. A restart forgets them, the way the light
  would let them dull.
  """
  use Server.WorldHook, world: "glintwold"

  alias Server.{Economy, Lamps, Repo, WorldItems}

  @min_gap_ms 400
  @colors ~w(gold teal rose violet)

  # ── the clock and the light (twins of FacetLight / GwAlmanac, held to tests/test_gw_almanac.gd's vectors) ──

  @doc "The shared clock: unix ms (shifted in tests)."
  def unix_now,
    do: System.system_time(:millisecond) + Keyword.get(Application.get_env(:server, __MODULE__, []), :shift_ms, 0)

  @doc "The light's angle (radians, toward the light, screen space) at `unix_ms`: FacetLight.angle."
  @spec angle(integer(), number(), number()) :: float()
  def angle(unix_ms, period_s \\ 600, start_deg \\ -135) do
    p = max(1.0, period_s * 1.0) * 1000.0
    turn = (unix_ms - :math.floor(unix_ms / p) * p) / p
    wrap(start_deg * :math.pi() / 180.0 + turn * 2.0 * :math.pi())
  end

  defp wrap(a) do
    tau = 2.0 * :math.pi()
    a - :math.floor((a + :math.pi()) / tau) * tau
  end

  @doc "Which quarter (0..3) of the sky an angle stands in: GwAlmanac.quarter."
  @spec quarter(float()) :: 0..3
  def quarter(a) do
    q = trunc(:math.floor((wrap(a) + :math.pi()) / (:math.pi() / 2)))
    q |> max(0) |> min(3)
  end

  @doc "The quarter at `unix_ms` for a spec core (its art's ground `light_period` / `light_start`): GwAlmanac.quarter_at."
  @spec quarter_at(integer(), map()) :: 0..3
  def quarter_at(unix_ms, core) do
    g = get_in(core, ["art", "entities", "ground"]) || %{}
    quarter(angle(unix_ms, num(g["light_period"], 600), num(g["light_start"], -135)))
  end

  # ── the spec ──

  defp block(core, key), do: get_in(core, ["glintwold", key]) || %{}

  defp prop_pos(core, id) do
    Enum.find_value(core["props"] || [], fn
      %{"id" => ^id, "position" => [x, y]} -> {x, y}
      _ -> nil
    end)
  end

  defp spot(cfg, i) when is_integer(i) and i >= 0 do
    case Enum.at(cfg["spots"] || [], i) do
      [x, y] when is_number(x) and is_number(y) -> {x, y}
      _ -> nil
    end
  end

  defp spot(_cfg, _i), do: nil

  defp glints(core) do
    case block(core, "cutter")["glints"] do
      l when is_list(l) and length(l) == 4 -> l
      _ -> Enum.map(@colors, &"gw_glint_#{&1}")
    end
  end

  # ── events ──

  @impl true
  def handle(event, payload, ctx) when is_map(payload) do
    last = Map.get(ctx.state, :last)

    if last != nil and ctx.now - last < @min_gap_ms do
      [{:push, refusal(event), %{reason: "too_soon"}}]
    else
      handle_paced(event, payload, %{ctx | state: Map.put(ctx.state, :last, ctx.now)})
    end
  end

  def handle(_event, _payload, _ctx), do: []

  defp refusal("cut"), do: "cut_refused"
  defp refusal("set"), do: "set_refused"
  defp refusal(_), do: "refused"

  defp handle_paced("cut", _p, ctx) do
    cfg = block(ctx.core, "cutter")
    at = prop_pos(ctx.core, cfg["id"] || "gw_cutter")
    rough_key = cfg["rough"] || "gw_rough"
    q = quarter_at(unix_now(), ctx.core)
    glint = Enum.at(glints(ctx.core), q)
    ids = WorldItems.ids([rough_key, glint])

    cond do
      at == nil or not Server.WorldHook.near?(ctx.pos, at, num(cfg["reach"], 48) + 12) ->
        [{:push, "cut_refused", %{reason: "away"}}, {:state, ctx.state}]

      ids[rough_key] == nil or ids[glint] == nil or Economy.owned_quantity(ctx.user_id, ids[rough_key]) < 1 ->
        [{:push, "cut_refused", %{reason: "need"}}, {:state, ctx.state}]

      true ->
        ctxt = %{"source" => "glintwold_cut", "quarter" => q}

        result =
          Repo.transaction(fn ->
            with {:ok, _} <- Economy.consume(ctx.user_id, ids[rough_key], 1, txn_type: "sink", context: ctxt),
                 {:ok, _} <- Economy.grant_stack(ctx.user_id, ids[glint], 1, txn_type: "craft", context: ctxt) do
              glint
            else
              {:error, r} -> Repo.rollback(r)
              other -> Repo.rollback(other)
            end
          end)

        case result do
          {:ok, item} -> [{:push, "cut_ok", %{item: item, quarter: q}}, :inventory, {:state, ctx.state}]
          _ -> [{:push, "cut_refused", %{reason: "need"}}, {:state, ctx.state}]
        end
    end
  end

  defp handle_paced("set", %{"setting" => i, "item" => item}, ctx) when is_integer(i) and is_binary(item) do
    cfg = block(ctx.core, "settings")
    at = spot(cfg, i)
    keys = glints(ctx.core)
    color = Enum.find_index(keys, &(&1 == item))
    ids = WorldItems.ids(keys)

    cond do
      at == nil ->
        [{:push, "set_refused", %{setting: i, reason: "no_setting"}}, {:state, ctx.state}]

      not Server.WorldHook.near?(ctx.pos, at, num(cfg["reach"], 44) + 12) ->
        [{:push, "set_refused", %{setting: i, reason: "away"}}, {:state, ctx.state}]

      held(ctx.world_id, i) != nil ->
        [{:push, "set_refused", %{setting: i, reason: "taken"}}, {:state, ctx.state}]

      color == nil or ids[item] == nil or Economy.owned_quantity(ctx.user_id, ids[item]) < 1 ->
        [{:push, "set_refused", %{setting: i, reason: "none"}}, {:state, ctx.state}]

      true ->
        case Economy.consume(ctx.user_id, ids[item], 1, txn_type: "sink", context: %{"source" => "glintwold_set", "setting" => i}) do
          {:ok, _} ->
            life = life_ms(cfg)
            name = clean_name(ctx.name)
            Lamps.light(ctx.world_id, "gw_set:#{i}:#{Enum.at(@colors, color)}:#{ctx.user_id}:#{name}", life)

            [
              {:broadcast, "glint_set",
               %{setting: i, color: Enum.at(@colors, color), by: ctx.user_id, name: name, left_ms: life, life_ms: life}},
              :inventory,
              {:state, ctx.state}
            ]

          _ ->
            [{:push, "set_refused", %{setting: i, reason: "none"}}, {:state, ctx.state}]
        end
    end
  end

  defp handle_paced(event, p, ctx), do: [{:push, refusal(event), Map.put(%{reason: "bad"}, :setting, p["setting"])}, {:state, ctx.state}]

  @impl true
  def join(ctx) do
    life = life_ms(block(ctx.core, "settings"))
    [{:push, "settings", %{set: Enum.map(set_glints(ctx.world_id), &Map.put(&1, :life_ms, life))}}]
  end

  # ── the shared rim ──

  @doc "Every glint set on the rim right now: `[%{setting, color, by, name, left_ms}]`."
  def set_glints(world_id) do
    for %{id: "gw_set:" <> rest, left_ms: left} <- Lamps.lit(world_id), rec = decode(rest), rec != nil,
        do: Map.put(rec, :left_ms, left)
  end

  defp held(world_id, i), do: Enum.find(set_glints(world_id), &(&1.setting == i))

  @doc false
  def decode(rest) do
    with [s, color, by, name] <- String.split(rest, ":", parts: 4),
         {i, ""} <- Integer.parse(s),
         true <- color in @colors do
      %{setting: i, color: color, by: by, name: name}
    else
      _ -> nil
    end
  end

  defp clean_name(n) when is_binary(n), do: n |> String.replace(~r/[^\p{L}\p{N} '\-]/u, "") |> String.slice(0, 40)
  defp clean_name(_), do: ""

  defp life_ms(cfg), do: trunc(min(max(num(cfg["life_s"], 1200), 30), 7200) * 1000)

  defp num(v, _d) when is_number(v), do: v * 1.0
  defp num(_v, d), do: d * 1.0
end

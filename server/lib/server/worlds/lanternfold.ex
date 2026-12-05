defmodule Server.Worlds.Lanternfold do
  @moduledoc """
  LANTERNFOLD's own server hook (docs/worlds/lanternfold.md; docs/world-kit.md, "Your own world director"): the parts of
  living by the great lantern that are shared, or that take and give things. All of it is read from the spec's
  `lanternfold` block. (Tonight's bill pays through the kit's daily find, `lf_bill`, so it needs nothing here.)

    * `keep` `%{pf, sp, cx, cs, cf}`: ask the cliff to keep your shadow. Honoured while you stand in the lantern's light
      by the server's own last-known position, and the server works out your own shadow from there (`project/3`, the
      twin of the client's ShadowCast.project, held to the same vectors): where on the face (`x`) and how big (`s`).
      Your companion's shadow comes along if you say it was in the light (`sp` its species, `cx` / `cs` its place and
      size), clamped to the face, since the server doesn't know where a companion stands. Kept for `keep.life_s` for
      everyone in the world; broadcasts `kept` (one record, below); refusals `keep_refused` `%{reason}` ("away",
      "too_soon").
    * `cut`: at the puppeteer's cart with `slides.offcuts` paper offcuts, cut a paper cut-out (one taken, one given, in
      one transaction; a shape you don't have yet if there is one). Pushes `cut_ok` `%{item}` then the bag; refusals
      `cut_refused` `%{reason}` ("away", "need", "too_soon").
    * `hold_up` `%{item}`: hold one of your cut-outs up to the great lantern, and its giant shadow sails across the
      cliff for everyone for `slides.life_s`. One at a time in a world. Not used up. Broadcasts `slide`
      `%{item, by, name, left_ms, life_ms, dir}`; refusals `hold_refused` `%{reason}` ("away", "busy", "none",
      "too_soon").
    * on joining: `stage` `%{kept: [record], slide: record | nil}`, what the cliff shows right now.

  A kept record is `%{id, by, x, s, f, sp, cx, cs, cf, left_ms, life_ms}` (`f` / `cf` the way each faces, +1 or -1).
  The shared state is kept in `Server.Lamps`' table, a plain "this id, warm until then" store per world (as Ebbmere
  keeps its sandcastles there): the record is written into the id itself. A restart forgets them, the way the cliff
  would let them go.
  """
  use Server.WorldHook, world: "lanternfold"

  alias Server.{Economy, Lamps, Repo, WorldItems}

  @min_gap_ms 400

  # ── the projection (the twin of ShadowCast.project, held to tests/test_lf_stage.gd's vectors) ──

  @doc """
  The shadow a thing standing at ground point `{x, y}` throws on the face (`%{"x0", "x1", "base_y", "height"}`) from
  the lantern's ground point: `%{ok, s, x, on_face}`. The twin of the client's ShadowCast.project (z = 0).
  """
  @spec project(map(), {number(), number()}, {number(), number()}) :: map()
  def project(face, {lx, ly}, {x, y}) do
    big_d = ly - num(face["base_y"], 0)
    d = ly - y

    cond do
      big_d <= 20 or d < 20 or d > big_d + 0.001 ->
        %{ok: false, s: 0.0, x: 0.0, on_face: false}

      big_d / d > 4.5 ->
        %{ok: false, s: big_d / d, x: 0.0, on_face: false}

      true ->
        s = big_d / d
        sx = lx + (x - lx) * s
        %{ok: true, s: s, x: sx, on_face: sx >= num(face["x0"], 0) and sx <= num(face["x1"], 0)}
    end
  end

  # ── the spec ──

  defp reveal(core), do: get_in(core, ["secret", "reveal"]) || %{}
  defp block(core, key), do: get_in(core, ["lanternfold", key]) || %{}

  defp lantern(core) do
    case reveal(core)["lantern"] do
      [x, y] when is_number(x) and is_number(y) -> {x, y}
      _ -> {0, 0}
    end
  end

  defp face(core), do: reveal(core)["face"] || %{}

  defp prop_pos(core, id) do
    Enum.find_value(core["props"] || [], fn
      %{"id" => ^id, "position" => [x, y]} -> {x, y}
      _ -> nil
    end)
  end

  defp cutouts(core), do: Map.keys(block(core, "slides")["cutouts"] || %{}) |> Enum.sort()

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

  defp refusal("keep"), do: "keep_refused"
  defp refusal("cut"), do: "cut_refused"
  defp refusal("hold_up"), do: "hold_refused"
  defp refusal(_), do: "refused"

  defp handle_paced("keep", p, ctx) do
    cfg = block(ctx.core, "keep")
    gap = trunc(num(cfg["gap_s"], 20) * 1000)
    last = Map.get(ctx.state, :last_keep)
    me = if is_list(ctx.pos), do: project(face(ctx.core), lantern(ctx.core), List.to_tuple(ctx.pos)), else: %{ok: false}

    cond do
      not (me.ok and me.on_face) ->
        [{:push, "keep_refused", %{reason: "away"}}, {:state, ctx.state}]

      last != nil and ctx.now - last < gap ->
        [{:push, "keep_refused", %{reason: "too_soon"}}, {:state, ctx.state}]

      true ->
        life_ms = trunc(min(max(num(cfg["life_s"], 900), 30), 3600) * 1000)
        n = Map.get(ctx.state, :kept, 0) + 1
        rec = kept_record(ctx, me, p, n)
        Lamps.light(ctx.world_id, encode(rec), life_ms)
        out = Map.merge(rec, %{left_ms: life_ms, life_ms: life_ms})
        [{:broadcast, "kept", out}, {:state, ctx.state |> Map.put(:last_keep, ctx.now) |> Map.put(:kept, n)}]
    end
  end

  defp handle_paced("cut", _p, ctx) do
    cfg = block(ctx.core, "slides")
    need = trunc(num(cfg["offcuts"], 3))
    cart = prop_pos(ctx.core, cfg["cart"] || "puppeteer_cart")
    ids = WorldItems.ids(["lf_offcut" | cutouts(ctx.core)])
    offcut = ids["lf_offcut"]

    cond do
      cart == nil or not Server.WorldHook.near?(ctx.pos, cart, num(cfg["cart_reach"], 56) + 10) ->
        [{:push, "cut_refused", %{reason: "away"}}, {:state, ctx.state}]

      offcut == nil or Economy.owned_quantity(ctx.user_id, offcut) < need ->
        [{:push, "cut_refused", %{reason: "need"}}, {:state, ctx.state}]

      true ->
        shape = pick_shape(ctx.user_id, cutouts(ctx.core), ids, ctx.now)
        ctxt = %{"source" => "lanternfold_cut"}

        result =
          Repo.transaction(fn ->
            with {:ok, _} <- Economy.consume(ctx.user_id, offcut, need, txn_type: "sink", context: ctxt),
                 {:ok, _} <- Economy.grant_stack(ctx.user_id, ids[shape], 1, txn_type: "craft", context: ctxt) do
              shape
            else
              {:error, r} -> Repo.rollback(r)
              other -> Repo.rollback(other)
            end
          end)

        case result do
          {:ok, shape} -> [{:push, "cut_ok", %{item: shape}}, :inventory, {:state, ctx.state}]
          _ -> [{:push, "cut_refused", %{reason: "need"}}, {:state, ctx.state}]
        end
    end
  end

  defp handle_paced("hold_up", %{"item" => item}, ctx) when is_binary(item) do
    cfg = block(ctx.core, "slides")
    ids = WorldItems.ids(cutouts(ctx.core))
    busy = current_slide(ctx.world_id)

    cond do
      not Server.WorldHook.near?(ctx.pos, lantern(ctx.core), num(cfg["lantern_reach"], 64) + 10) ->
        [{:push, "hold_refused", %{reason: "away"}}, {:state, ctx.state}]

      not Map.has_key?(ids, item) or Economy.owned_quantity(ctx.user_id, ids[item]) < 1 ->
        [{:push, "hold_refused", %{reason: "none"}}, {:state, ctx.state}]

      busy != nil ->
        [{:push, "hold_refused", %{reason: "busy", left_ms: busy.left_ms}}, {:state, ctx.state}]

      true ->
        life_ms = trunc(min(max(num(cfg["life_s"], 45), 10), 300) * 1000)
        dir = if rem(:erlang.phash2({ctx.user_id, ctx.now}), 2) == 0, do: 1, else: -1
        Lamps.light(ctx.world_id, "lf_slide:#{item}:#{dir}:#{ctx.user_id}", life_ms)

        [
          {:broadcast, "slide", %{item: item, by: ctx.user_id, name: ctx.name || "", dir: dir, left_ms: life_ms, life_ms: life_ms}},
          {:state, ctx.state}
        ]
    end
  end

  defp handle_paced(event, _p, ctx), do: [{:push, refusal(event), %{reason: "bad"}}, {:state, ctx.state}]

  @impl true
  def join(ctx) do
    keep_life = trunc(min(max(num(block(ctx.core, "keep")["life_s"], 900), 30), 3600) * 1000)
    slide_life = trunc(min(max(num(block(ctx.core, "slides")["life_s"], 45), 10), 300) * 1000)
    lit = Lamps.lit(ctx.world_id)

    kept =
      for %{id: "lf_kept:" <> _ = id, left_ms: left} <- lit, rec = decode(id), rec != nil,
          do: Map.merge(rec, %{left_ms: left, life_ms: keep_life})

    slide =
      case current_slide(ctx.world_id) do
        nil -> nil
        s -> Map.put(s, :life_ms, slide_life)
      end

    [{:push, "stage", %{kept: kept, slide: slide}}]
  end

  # ── helpers ──

  # A shape this player has none of yet (the first by a stable hash), else any.
  defp pick_shape(user_id, shapes, ids, now) do
    missing = Enum.filter(shapes, fn k -> ids[k] && Economy.owned_quantity(user_id, ids[k]) == 0 end)
    pool = if missing == [], do: Enum.filter(shapes, &ids[&1]), else: missing
    Enum.at(pool, rem(:erlang.phash2({user_id, now}), max(1, length(pool))))
  end

  defp current_slide(world_id) do
    Enum.find_value(Lamps.lit(world_id), fn
      %{id: "lf_slide:" <> rest, left_ms: left} ->
        case String.split(rest, ":", parts: 3) do
          [item, dir, by] -> %{item: item, dir: String.to_integer(dir), by: by, name: "", left_ms: left}
          _ -> nil
        end

      _ ->
        nil
    end)
  end

  defp kept_record(ctx, me, p, n) do
    f = sign(p["pf"])
    sp = if is_binary(p["sp"]) and Regex.match?(~r/^[a-z]{1,16}$/, p["sp"]), do: p["sp"], else: ""
    fc = face(ctx.core)
    x0 = num(fc["x0"], -200)
    x1 = num(fc["x1"], 200)
    cx = num(p["cx"], me.x) |> max(x0) |> min(x1)
    cs = num(p["cs"], me.s) |> max(1.0) |> min(4.5)

    %{
      id: "#{ctx.user_id}:#{n}",
      by: ctx.user_id,
      x: Float.round(me.x * 1.0, 1),
      s: Float.round(me.s * 1.0, 3),
      f: f,
      sp: sp,
      cx: Float.round(cx * 1.0, 1),
      cs: Float.round(cs * 1.0, 3),
      cf: sign(p["cf"])
    }
  end

  # The record lives in the store's id: "lf_kept:<by>:<n>|x|s|f|sp|cx|cs|cf".
  defp encode(r), do: "lf_kept:" <> Enum.join([r.id, r.x, r.s, r.f, r.sp, r.cx, r.cs, r.cf], "|")

  @doc false
  def decode("lf_kept:" <> rest) do
    with [id, x, s, f, sp, cx, cs, cf] <- String.split(rest, "|"),
         [by | _] <- String.split(id, ":"),
         {x, _} <- Float.parse(x),
         {s, _} <- Float.parse(s),
         {f, _} <- Integer.parse(f),
         {cx, _} <- Float.parse(cx),
         {cs, _} <- Float.parse(cs),
         {cf, _} <- Integer.parse(cf) do
      %{id: id, by: by, x: x, s: s, f: f, sp: sp, cx: cx, cs: cs, cf: cf}
    else
      _ -> nil
    end
  end

  def decode(_), do: nil

  defp sign(v) when is_number(v) and v < 0, do: -1
  defp sign(_), do: 1

  defp num(v, _d) when is_number(v), do: v * 1.0
  defp num(_v, d), do: d * 1.0
end

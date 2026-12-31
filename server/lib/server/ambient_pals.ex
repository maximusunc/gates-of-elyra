defmodule Server.AmbientPals do
  @moduledoc """
  The server-authoritative AMBIENT PALS for one world: small creatures that wander and loiter as shared
  set-dressing, so the world reads as alive even when few players are online (the SVG's "ambient pals —
  not yours"). Pure logic (no process, no I/O) — `Server.World` owns one per world, ticks it ~10 Hz, and
  fans the resulting transforms out on the world's state topic, so every player sees the same pal in the
  same spot.

  Each pal runs a tiny PAUSE → ROAM machine: it rests, picks a random point within `roam_radius` of its
  `home`, ambles there at a gentle speed, then rests again. It carries its own reproducible RNG stream
  (seeded from its id), so the wander is varied between pals but stable across a process restart — no
  wall-clock or global randomness leaks in.

  ## Obstacle avoidance (server-authoritative)

  Pals avoid the world's solids: they never aim a wander target into one, slide around any they graze,
  and start clear of one their home sits on. This is the Elixir port of the client's `Solids` — it
  builds the SAME circle obstacles from the spec (hand-placed `trees`, great-tree `landmarks`, the tall
  `props`, and blocking `ponds`, each along its wobbly drawn bank as the client's `PondShape` has it) and resolves with the same clamp-to-bounds + push-out-of-circles pass,
  using a pal body radius of `collision.body_radius + collision.margin`.

  The border-ring treeline is generated server-side now (`Server.WorldBorder`) and baked into the spec as
  `border_trees`; the sim adds those as tree circles like any other, so pals avoid the real treeline — the
  same points the client draws and collides its avatars against. SEGMENT walls count too: the maze's
  `hedges` and a souk's `walls` (each `from`/`to` with a `thickness`), pushed off their nearest point
  exactly like the client's `Solids.nearest_point`, so the Bazaar's walking crowd stays in its lane. A
  pal that gets wedged abandons its target after a moment (the stuck-guard) rather than grinding into a
  trunk forever.

  ## Shy creatures (Nocthollow)

  A world whose spec has a `shy` block has creatures that mind people: anyone WALKING within `reach` px sends them
  off, `haste` times as fast as they usually go, and once somebody has been still for `calm_s` seconds they come nearer,
  up to `near` px of them (never closer) from as far as `notice`. A pal that says `"shy": false` stays put and lets
  the client draw it shutting (a snail). A pal may have its own `speed`. `tick/3` is told where the people are; how
  long each has been still is kept here. It never leaves the ground round its home by much.

  Wire shape (`to_list/1`): `[%{id: String, p: [x, y], l: [lx, ly]}]` — position and a facing unit
  vector, the same `[x, y]` JSON encoding the live-transform fan-out uses.
  """

  @speed 26.0          # px/sec while roaming — an unhurried amble
  @arrive 4.0          # px: close enough to a target to count as arrived
  @pause_min 1.2       # seconds at rest before choosing a new wander target
  @pause_max 3.6
  @linger_min 0.6      # seconds to settle on arrival before the next pause window
  @linger_max 2.0
  @default_roam 80.0
  @target_tries 8      # how many times to re-roll a wander target that lands in a solid
  @stuck_limit 1.2     # seconds of no progress before a wedged pal gives up its target
  @default_radius 8.0  # fallback pal body radius if the spec has no collision block

  # Built-in "solid" prop types and their blocking radii — must match the client's `Solids.SOLID_TYPES`.
  @solid_types %{
    "bench" => 11.0,
    "signpost" => 7.0,
    "lantern" => 6.0,
    "crystal" => 9.0,
    "log" => 13.0,
    "berry_bush" => 9.0
  }

  @walking 9.0         # px/sec: somebody going faster than this is walking about
  @flee_step 46.0      # how far a shy one makes off at a time...
  @flee_slack 30.0     # ...and how far past its usual ground it will go to do it

  defstruct pals: [], obstacles: [], bounds: nil, radius: @default_radius, shy: nil, people: %{}

  @doc """
  Build the sim from a world spec's `core` map. Reads `ambient_pals` (the pals) plus the geometry it
  must avoid (`trees`/`landmarks`/`props`/`ponds`/`collision`/`bounds`). Returns an empty sim if the
  world has no pals.
  """
  def new(core) when is_map(core) do
    defs = Map.get(core, "ambient_pals", [])

    if is_list(defs) and defs != [] do
      geom = %__MODULE__{
        obstacles: build_obstacles(core),
        bounds: build_bounds(core),
        radius: build_radius(core),
        shy: build_shy(core)
      }

      pals =
        defs
        |> Enum.with_index()
        |> Enum.map(fn {d, i} -> seed_pal(d, i, geom) end)
        |> Enum.reject(&is_nil/1)

      %{geom | pals: pals}
    else
      %__MODULE__{}
    end
  end

  def new(_), do: %__MODULE__{}

  @doc "What a body can't walk through in this world's spec (circles `%{c, r}` and walls `%{a, b, r}`), for other rules (the picnic blanket)."
  def obstacles(core) when is_map(core), do: build_obstacles(core)

  @doc "Whether this world has any ambient pals (so `Server.World` can skip ticking when it doesn't)."
  def any?(%__MODULE__{pals: pals}), do: pals != []

  @doc "Whether its creatures mind people, so `tick/3` wants to be told where they are."
  def shy?(%__MODULE__{shy: shy}), do: shy != nil

  @doc """
  Advance every pal by `dt` seconds, returning the new sim state. `people`: `%{id => {x, y}}`, everybody who is here
  (only a world with a `shy` block looks at them).
  """
  def tick(state, dt, people \\ %{})

  def tick(%__MODULE__{shy: nil, pals: pals} = state, dt, _people) when is_number(dt) do
    # each pal only ever checks the solids near its home disk (a big wood has thousands of trees)
    %{state | pals: Enum.map(pals, fn pal -> step(pal, dt, %{state | obstacles: pal.obs}) end)}
  end

  def tick(%__MODULE__{pals: pals, shy: shy} = state, dt, people) when is_number(dt) do
    who = watch(state.people, people, dt)
    {walking, still} = who |> Map.values() |> Enum.split_with(&(&1.still < 0.5))
    still = Enum.filter(still, &(&1.still >= shy.calm_s))

    pals =
      Enum.map(pals, fn pal ->
        near = %{state | obstacles: pal.obs}
        pal |> mind(walking, still, shy, near) |> step(dt, near)
      end)

    %{state | pals: pals, people: who}
  end

  # How long each person has been standing still.
  defp watch(before, people, dt) do
    Map.new(people, fn {id, pos} ->
      still =
        case Map.get(before, id) do
          nil -> 0.0
          %{pos: was, still: s} -> if distance(was, pos) / dt > @walking, do: 0.0, else: s + dt
        end

      {id, %{pos: pos, still: still}}
    end)
  end

  # What a shy pal makes of who's about: somebody walking up sends it off; when all is quiet it means to come nearer
  # to somebody who has long been still, the next time it sets out.
  defp mind(%{shy: false} = pal, _walking, _still, _shy, _state), do: pal

  defp mind(pal, walking, still, shy, state) do
    case nearest(walking, pal.pos) do
      {d, from} when d < shy.reach ->
        if pal.haste > 1.0 and pal.phase == :roam and distance(pal.pos, pal.target) > 12.0,
          do: pal,
          else: flee(pal, from, shy, state)

      _ ->
        friend =
          case nearest(still, pal.pos) do
            {d, at} when d < shy.notice -> at
            _ -> nil
          end

        %{pal | haste: if(pal.phase == :roam, do: pal.haste, else: 1.0), friend: friend}
    end
  end

  defp nearest(people, pos) do
    people |> Enum.map(&{distance(&1.pos, pos), &1.pos}) |> Enum.min(fn -> nil end)
  end

  defp flee(%{pos: {x, y}} = pal, {fx, fy}, shy, state) do
    away = :math.atan2(y - fy, x - fx)

    to =
      Enum.find_value([0.0, 0.7, -0.7, 1.4, -1.4], fn turn ->
        p = {x + @flee_step * :math.cos(away + turn), y + @flee_step * :math.sin(away + turn)}
        if distance(p, pal.home) <= pal.roam + @flee_slack and not blocked?(p, state), do: p
      end)

    # with nowhere to go it stays where it is (and is drawn shut)
    if to,
      do: %{pal | phase: :roam, target: to, haste: shy.haste, stuck: 0.0, friend: nil},
      else: %{pal | phase: :pause, timer: 0.5, haste: 1.0, friend: nil}
  end

  @doc "The current pal transforms as the client wire shape: `[%{id, p: [x, y], l: [lx, ly]}]`."
  def to_list(%__MODULE__{pals: pals}) do
    Enum.map(pals, fn p ->
      {px, py} = p.pos
      {lx, ly} = p.facing
      %{id: p.id, p: [px, py], l: [lx, ly]}
    end)
  end

  # --- pal lifecycle ---

  defp seed_pal(d, i, geom) when is_map(d) do
    id = to_string(Map.get(d, "id", "pal_#{i}"))
    home = vec(Map.get(d, "home", [0, 0]))
    roam = num(Map.get(d, "roam_radius", @default_roam))
    rng = :rand.seed_s(:exsp, {:erlang.phash2(id), i + 1, 1})
    {pause, rng} = rand_range(rng, @pause_min, @pause_max)
    obs = local_obstacles(home, roam, geom)
    # Start clear of any solid the home happens to sit on (e.g. a pal placed by a log).
    pos = resolve(home, %{geom | obstacles: obs})

    %{
      id: id,
      home: home,
      roam: roam,
      look: Map.get(d, "look", %{}),
      pos: pos,
      target: pos,
      facing: {0.0, 1.0},
      phase: :pause,
      timer: pause,
      stuck: 0.0,
      rng: rng,
      obs: obs,
      speed: num(Map.get(d, "speed", @speed)),
      shy: Map.get(d, "shy", true) == true,
      haste: 1.0,
      friend: nil
    }
  end

  defp seed_pal(_, _, _), do: nil

  # The solids a pal could ever touch: those within reach of its home disk (targets are picked inside the disk,
  # and a straight walk between two points of a disk stays in it; a push out of a solid moves it a body's width
  # at most). A pond's bank wobbles up to ~20% past its radius.
  @local_slack 40.0
  defp local_obstacles(home, roam, %__MODULE__{obstacles: obs, radius: r}) do
    Enum.filter(obs, fn o ->
      far = distance(home, nearest_point(o, home)) - o.r * 1.25
      far <= roam + r + @local_slack
    end)
  end

  # Resting: count the pause down, then pick a fresh (obstacle-free) target and start ambling.
  defp step(%{phase: :pause, timer: t} = pal, dt, state) do
    t = t - dt
    if t <= 0.0, do: start_roam(pal, state), else: %{pal | timer: t}
  end

  # Ambling: step toward the target, sliding out of any solid; settle on arrival, give up if wedged.
  defp step(%{phase: :roam, pos: {px, py} = from, target: {tx, ty}} = pal, dt, state) do
    dx = tx - px
    dy = ty - py
    dist = :math.sqrt(dx * dx + dy * dy)
    step_len = pal.speed * pal.haste * dt

    if dist <= max(@arrive, step_len) do
      {linger, rng} = rand_range(pal.rng, @linger_min, @linger_max)
      %{pal | pos: resolve({tx, ty}, state), phase: :pause, timer: linger, stuck: 0.0, rng: rng}
    else
      resolved = resolve({px + dx / dist * step_len, py + dy / dist * step_len}, state)
      moved = distance(from, resolved)
      stuck = if moved < 0.5 * step_len, do: pal.stuck + dt, else: 0.0

      if stuck > @stuck_limit do
        {linger, rng} = rand_range(pal.rng, @linger_min, @linger_max)
        %{pal | pos: resolved, phase: :pause, timer: linger, stuck: 0.0, rng: rng}
      else
        %{pal | pos: resolved, facing: facing_from(from, resolved) || pal.facing, stuck: stuck}
      end
    end
  end

  # Pick a wander target inside the home disk that isn't sitting in a solid (re-roll up to @target_tries,
  # then settle for home, which is already clear), and head for it.
  defp start_roam(%{home: home, roam: roam, rng: rng} = pal, state) do
    {target, rng} = pick_target(home, roam, rng, state, @target_tries)
    {closer, rng} = come_nearer(%{pal | rng: rng}, state)
    %{pal | phase: :roam, target: closer || target, rng: rng}
  end

  # A step or two nearer to somebody who has long been still, but never right up to them.
  defp come_nearer(%{friend: nil, rng: rng}, _state), do: {nil, rng}

  defp come_nearer(%{friend: {fx, fy} = at, pos: {x, y} = pos, rng: rng} = pal, state) do
    {turn, rng} = rand_range(rng, -0.5, 0.5)
    {by, rng} = rand_range(rng, 20.0, 50.0)
    r = max(state.shy.near, distance(pos, at) - by)
    a = :math.atan2(y - fy, x - fx) + turn
    p = {fx + r * :math.cos(a), fy + r * :math.sin(a)}
    ok = distance(p, pal.home) <= pal.roam + @flee_slack and not blocked?(p, state)
    {if(ok, do: p), rng}
  end

  defp pick_target(home, roam, rng, state, tries) do
    {cand, rng} = random_point_in_disk(home, roam, rng)

    cond do
      not blocked?(cand, state) -> {cand, rng}
      tries <= 1 -> {home, rng}
      true -> pick_target(home, roam, rng, state, tries - 1)
    end
  end

  # A uniform random point in the disk of radius `roam` around home (sqrt keeps it uniform, not
  # centre-biased).
  defp random_point_in_disk({hx, hy}, roam, rng0) do
    {ang, rng1} = rand_range(rng0, 0.0, 2.0 * :math.pi())
    {u, rng2} = :rand.uniform_s(rng1)
    radius = roam * :math.sqrt(u)
    {{hx + radius * :math.cos(ang), hy + radius * :math.sin(ang)}, rng2}
  end

  # --- collision: the Elixir port of the client's Solids.build / Solids.resolve ---
  # An obstacle is a circle %{c: {x, y}, r} or a segment %{a: {x, y}, b: {x, y}, r} (a wall with half its
  # thickness as r); both are handled through nearest_point/2, as on the client.

  defp build_obstacles(core) do
    cfg = Map.get(core, "collision", %{})
    tree_r = num(Map.get(cfg, "tree_radius", 7.0))
    great_r = num(Map.get(cfg, "great_tree_radius", 16.0))
    pond_blocks = Map.get(cfg, "pond_blocks", true) == true
    organic = organic_ponds?(core)

    # A tree KIND may have its own radius (the collision block's "kind_radius", as on the client's Solids.build):
    # a fern or a flower clump is 0 and blocks nothing.
    kind_r = Map.get(cfg, "kind_radius", %{})
    kind_r = if is_map(kind_r), do: kind_r, else: %{}

    trees =
      list(Map.get(core, "trees"))
      |> Enum.map(fn t -> %{c: vec(t), r: tree_kind_radius(t, kind_r, tree_r)} end)
      |> Enum.filter(fn o -> o.r > 0.0 end)
    # The server-generated border treeline (baked into the spec as `border_trees`), each a tree circle.
    border = for t <- list(Map.get(core, "border_trees")), do: %{c: vec(t), r: tree_r}
    landmarks = for lm <- list(Map.get(core, "landmarks")), do: %{c: vec(Map.get(lm, "position", [0, 0])), r: great_r}

    props =
      for it <- list(Map.get(core, "props")),
          type = to_string(Map.get(it, "type", "")),
          solid?(it, type),
          do: %{c: vec(Map.get(it, "position", [0, 0])), r: prop_radius(it, type)}

    ponds =
      if pond_blocks do
        single = case Map.get(core, "pond") do
          p when is_map(p) -> [pond_solid(p, organic)]
          _ -> []
        end

        single ++ Enum.map(list(Map.get(core, "ponds")), &pond_solid(&1, organic))
      else
        []
      end

    walls =
      for key <- ["hedges", "walls", "fences"], w <- list(Map.get(core, key)),
          do: %{a: vec(Map.get(w, "from", [0, 0])), b: vec(Map.get(w, "to", [0, 0])), r: num(Map.get(w, "thickness", 28.0)) * 0.5}

    trees ++ border ++ landmarks ++ props ++ ponds ++ walls
  end

  # The point of an obstacle nearest to (x, y): its centre for a circle, the closest point on the
  # segment for a wall (the client's Solids.nearest_point).
  defp nearest_point(%{c: c}, _p), do: c

  defp nearest_point(%{a: {ax, ay}, b: {bx, by}}, {px, py}) do
    dx = bx - ax
    dy = by - ay
    len2 = dx * dx + dy * dy
    t = if len2 == 0, do: 0.0, else: clampf(((px - ax) * dx + (py - ay) * dy) / len2, 0.0, 1.0)
    {ax + t * dx, ay + t * dy}
  end

  defp solid?(it, type), do: Map.get(it, "solid", Map.has_key?(@solid_types, type)) == true
  defp prop_radius(it, type), do: num(Map.get(it, "collision_radius", Map.get(@solid_types, type, 8.0)))
  # A pond blocks along its drawn, wobbly bank (the client's PondShape): it carries the bank's seed and
  # reach/2 reads its radius toward whoever pushes on it. A soft world's (Bobbledown's) water is round.
  defp pond_solid(p, organic) do
    {cx, cy} = c = vec(Map.get(p, "center", [0, 0]))
    base = %{c: c, r: num(Map.get(p, "radius", 0.0))}
    if organic, do: Map.put(base, :seed, pond_seed(cx, cy)), else: base
  end

  # Every world draws wobbly ponds except one whose art renders its ground "soft", "paint" or "glow" (the Vale's are laid as true circles).
  defp organic_ponds?(core) do
    get_in_map(core, ["art", "entities", "ground", "render"]) not in ["soft", "paint", "glow"]
  end

  defp get_in_map(m, []), do: m
  defp get_in_map(m, [k | rest]) when is_map(m), do: get_in_map(Map.get(m, k), rest)
  defp get_in_map(_, _), do: nil

  # --- the bank of a pond: the Elixir twin of the client's PondShape (keep the two in step) ---

  @tau 2 * :math.pi()

  # A pond's seed from its centre: fposmod(x * 0.013 + y * 0.021, TAU).
  defp pond_seed(x, y) do
    v = x * 0.013 + y * 0.021
    v - @tau * Float.floor(v / @tau)
  end

  # The bank's distance from the centre at angle `a`.
  @doc false
  def bank_radius(a, radius, seed) do
    wobble =
      0.11 * :math.sin(3.0 * a + seed) + 0.06 * :math.sin(5.0 * a - seed * 1.7) +
        0.035 * :math.sin(8.0 * a + seed * 2.3)

    radius * (1.0 + wobble)
  end

  # How far an obstacle reaches from its nearest point toward (x, y): its radius, except for a pond,
  # whose bank is nearer or farther depending on the direction (the client's Solids.reach).
  defp reach(%{c: {cx, cy}, r: r, seed: seed}, {x, y}) do
    dx = x - cx
    dy = y - cy
    if dx * dx + dy * dy < 1.0e-6, do: r * (1.0 - 0.205), else: bank_radius(:math.atan2(dy, dx), r, seed)
  end

  defp reach(%{r: r}, _p), do: r

  defp build_bounds(core) do
    case Map.get(core, "bounds") do
      %{"min" => [minx, miny | _], "max" => [maxx, maxy | _]} ->
        {num(minx), num(miny), num(maxx), num(maxy)}

      _ ->
        nil
    end
  end

  defp build_radius(core) do
    cfg = Map.get(core, "collision", %{})
    num(Map.get(cfg, "body_radius", 6.0)) + num(Map.get(cfg, "margin", 2.0))
  end

  defp build_shy(core) do
    case Map.get(core, "shy") do
      s when is_map(s) ->
        get = fn k, d -> num(Map.get(s, k, d)) end
        %{reach: get.("reach", 125.0), haste: get.("haste", 2.6), calm_s: get.("calm_s", 3.0), near: get.("near", 46.0), notice: get.("notice", 190.0)}

      _ ->
        nil
    end
  end

  # Keep a body of the sim's pal radius inside bounds and out of every circle: clamp, then two push
  # passes each followed by a clamp (corner stability), exactly like Solids.resolve.
  defp resolve(pos, %__MODULE__{obstacles: obs, bounds: bounds, radius: r}) do
    pos
    |> clamp_bounds(r, bounds)
    |> push_out(obs, r)
    |> clamp_bounds(r, bounds)
    |> push_out(obs, r)
    |> clamp_bounds(r, bounds)
  end

  defp push_out(point, obs, r) do
    Enum.reduce(obs, point, fn o, {x, y} ->
      {cx, cy} = nearest_point(o, {x, y})
      dx = x - cx
      dy = y - cy
      dist = :math.sqrt(dx * dx + dy * dy)
      min_dist = r + reach(o, {x, y})

      if dist < min_dist do
        {dx, dy, dist} = if dist < 0.0001, do: {0.0, -1.0, 0.0001}, else: {dx, dy, dist}
        {cx + dx / dist * min_dist, cy + dy / dist * min_dist}
      else
        {x, y}
      end
    end)
  end

  # Whether a point lies inside any solid (used to reject wander targets before committing to them).
  defp blocked?({x, y}, %__MODULE__{obstacles: obs, radius: r}) do
    Enum.any?(obs, fn o ->
      {cx, cy} = nearest_point(o, {x, y})
      dx = x - cx
      dy = y - cy
      orr = reach(o, {x, y})
      dx * dx + dy * dy < (r + orr) * (r + orr)
    end)
  end

  defp clamp_bounds({x, y}, _r, nil), do: {x, y}

  defp clamp_bounds({x, y}, r, {minx, miny, maxx, maxy}) do
    {clampf(x, minx + r, maxx - r), clampf(y, miny + r, maxy - r)}
  end

  # --- small helpers ---

  defp facing_from({ax, ay}, {bx, by}) do
    dx = bx - ax
    dy = by - ay
    d = :math.sqrt(dx * dx + dy * dy)
    if d < 0.0001, do: nil, else: {dx / d, dy / d}
  end

  defp distance({ax, ay}, {bx, by}), do: :math.sqrt(:math.pow(bx - ax, 2) + :math.pow(by - ay, 2))

  defp rand_range(rng, lo, hi) do
    {r, rng} = :rand.uniform_s(rng)
    {lo + r * (hi - lo), rng}
  end

  defp clampf(v, lo, hi), do: v |> max(lo) |> min(hi)

  defp tree_kind_radius([_, _, kind | _], kind_r, tree_r) when is_binary(kind) do
    case Map.get(kind_r, kind) do
      r when is_number(r) -> r * 1.0
      _ -> tree_r
    end
  end

  defp tree_kind_radius(_, _, tree_r), do: tree_r

  defp list(l) when is_list(l), do: l
  defp list(_), do: []

  defp vec([x, y | _]), do: {num(x), num(y)}
  defp vec(_), do: {0.0, 0.0}

  defp num(n) when is_number(n), do: n * 1.0
  defp num(_), do: 0.0
end

import Config

# Runtime configuration — evaluated at BOOT (for both `mix release` artifacts and plain `mix` runs),
# so it's the right place to read the environment. PORT is the single knob; the endpoint binds all
# interfaces by default so it's reachable across a LAN / from outside a container. A public
# deployment should sit behind a reverse proxy rather than widen this.
#
# SERVER_ROLE=dashboard starts the private stats dashboard INSTEAD of the game (Server.Dashboard, DEPLOYMENT.md
# "The dashboard"): the same release, as a second process with its own port and none of the game's.
dashboard? =
  case System.get_env("SERVER_ROLE") do
    "dashboard" -> true
    role when role in [nil, "", "game"] -> false
    role -> raise "SERVER_ROLE is #{inspect(role)}; it can be \"game\" (the default) or \"dashboard\"."
  end

# Under :test there is no listener (config/test.exs sets `server: false`), so skip the http config.
if config_env() != :test do
  config :server, Server.Endpoint,
    http: [ip: {0, 0, 0, 0}, port: String.to_integer(System.get_env("PORT") || "4000")]
end

# Home building's tunables, overridable at boot from the environment (defaults in config.exs). Seconds here,
# so `HOUSE_BUILD_SECONDS=60` makes a house take a minute.
seconds = fn name ->
  with v when v not in [nil, ""] <- System.get_env(name), do: String.to_integer(v) * 1000
end

integer = fn name ->
  with v when v not in [nil, ""] <- System.get_env(name), do: String.to_integer(v)
end

harvest =
  [
    chop_ms: seconds.("CHOP_SECONDS"),
    tree_regrow_ms: seconds.("TREE_REGROW_SECONDS"),
    pickup_regrow_ms: seconds.("PICKUP_REGROW_SECONDS"),
    wood_per_tree: integer.("WOOD_PER_TREE")
  ]
  |> Enum.reject(fn {_k, v} -> is_nil(v) end)

house =
  [
    build_ms: seconds.("HOUSE_BUILD_SECONDS"),
    wood: integer.("HOUSE_WOOD"),
    coins: integer.("HOUSE_COINS")
  ]
  |> Enum.reject(fn {_k, v} -> is_nil(v) end)

lamps =
  [warm_ms: seconds.("LAMP_WARM_SECONDS")]
  |> Enum.reject(fn {_k, v} -> is_nil(v) end)

garden =
  [
    grow_ms: seconds.("GARDEN_GROW_SECONDS"),
    open_ms: seconds.("GARDEN_OPEN_SECONDS"),
    wilt_ms: seconds.("GARDEN_WILT_SECONDS")
  ]
  |> Enum.reject(fn {_k, v} -> is_nil(v) end)

# DOZEWOOD's Nooks: NOOK_GRACE_SECONDS, how long a nook stays its owner's after they leave the world.
nooks =
  [grace_ms: seconds.("NOOK_GRACE_SECONDS")]
  |> Enum.reject(fn {_k, v} -> is_nil(v) end)

dream_stays =
  [stay_ms: seconds.("DREAM_STAYS_SECONDS")]
  |> Enum.reject(fn {_k, v} -> is_nil(v) end)

# DOZEWOOD's Odd Nights, for looking at one: ODD_NIGHT=sleepwalker (or upside_down) makes every day that kind.
odd_night =
  case System.get_env("ODD_NIGHT") do
    k when k in ["sleepwalker", "upside_down"] -> [force: k]
    _ -> []
  end

# Developer mode's "Fill my bag" (Server.Items.Dev), on a server that isn't the dev one.
if System.get_env("DEV_TOOLS") == "1", do: config(:server, dev_tools: true)

if config_env() != :test do
  if dream_stays != [], do: config(:server, Server.DreamStays, dream_stays)
  if odd_night != [], do: config(:server, Server.OddNights, odd_night)
  if harvest != [], do: config(:server, Server.Harvest, harvest)
  if lamps != [], do: config(:server, Server.Lamps, lamps)
  if garden != [], do: config(:server, Server.Garden, garden)
  if nooks != [], do: config(:server, Server.Nooks, nooks)
  if house != [], do: config(:server, Server.House, house)
end

# Database + secret. In prod both must be supplied; dev/test fall back to localhost defaults
# (config/dev.exs, config/test.exs) and the dev/test secret in config/config.exs.
if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  config :server, Server.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10")

  # (The dashboard signs nothing, so it isn't handed the game's secret.)
  if not dashboard? do
    secret_key_base =
      System.get_env("SECRET_KEY_BASE") ||
        raise """
        environment variable SECRET_KEY_BASE is missing.
        Generate one with: mix phx.gen.secret
        """

    config :server, Server.Endpoint, secret_key_base: secret_key_base
  end
end

if dashboard? and config_env() != :test do
  {:ok, ip} = (System.get_env("DASHBOARD_IP") || "127.0.0.1") |> String.to_charlist() |> :inet.parse_address()

  config :server, role: :dashboard

  # Only this machine can reach it unless DASHBOARD_IP says otherwise.
  config :server, Server.Dashboard,
    ip: ip,
    port: String.to_integer(System.get_env("DASHBOARD_PORT") || "4100")

  # Postgres itself refuses any write on these connections, and gives up on a question that takes too long.
  # Compiling these queries first (its JIT) takes far longer than just answering them.
  config :server, Server.Repo,
    pool_size: 3,
    parameters: [default_transaction_read_only: "on", statement_timeout: "20000", jit: "off"]
end

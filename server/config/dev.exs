import Config

# Local development DB. Override with DATABASE_URL (see runtime.exs) if your Postgres differs.
config :server, Server.Repo,
  url: System.get_env("DATABASE_URL") || "ecto://postgres:postgres@localhost/gates_of_elyra_dev",
  pool_size: 10

# For trying the shops: the Developer menu can fill your bag (Server.Items.Dev).
config :server, dev_tools: true

# And everyone here may use Developer mode, with nobody to grant it (Server.Accounts.developer?/1).
config :server, everyone_develops: true

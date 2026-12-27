defmodule Server.Dashboard do
  @moduledoc """
  The private stats dashboard: who plays, for how long, and how they're getting on. For whoever runs the server,
  and nobody else.

  It is deliberately not part of the game's web server. It runs as a second process from the same release
  (`SERVER_ROLE=dashboard`), with its own port, so there is no address on the game's server that leads to it.
  There is no login, so what keeps it private is that only this machine can reach its port, and it is opened to
  your VPN from there (DEPLOYMENT.md, "The dashboard"). Never point a public proxy or Funnel at it.

  It only reads: its database connections are read-only (config/runtime.exs) and it has no route that changes
  anything. `Server.Dashboard.Stats` asks the questions, `Server.Dashboard.Router` serves them and the page
  (`priv/dashboard`).
  """
  require Logger

  def child_spec(_opts) do
    config = Application.fetch_env!(:server, __MODULE__)

    if config[:ip] not in [{127, 0, 0, 1}, {0, 0, 0, 0, 0, 0, 0, 1}],
      do: Logger.info("The dashboard is listening on #{:inet.ntoa(config[:ip])}, and has no login: only you should be able to reach that.")

    Bandit.child_spec(plug: Server.Dashboard.Router, ip: config[:ip], port: config[:port])
  end
end

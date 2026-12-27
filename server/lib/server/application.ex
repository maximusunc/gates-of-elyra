defmodule Server.Application do
  @moduledoc """
  Boots the authoritative server: the Postgres Repo, the PubSub hub for fan-out, the Presence roster,
  the per-world process infrastructure (a Registry + DynamicSupervisor that host one `Server.World`
  per world_id), and the Phoenix Endpoint (a `UserSocket` over WebSocket at `/ws`, plus `/health` and
  the world-catalog routes). The transport is Phoenix Channels; Bandit serves HTTP under the endpoint.

  With `SERVER_ROLE=dashboard` it boots the private stats dashboard (`Server.Dashboard`) and nothing of the game.
  """
  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    Supervisor.start_link(children(Application.get_env(:server, :role, :game)),
      strategy: :one_for_one,
      name: Server.Supervisor
    )
  end

  @doc "What runs in each role. The dashboard and the game are never in the same process."
  @spec children(:game | :dashboard) :: [Supervisor.child_spec() | {module(), term()} | module()]
  def children(:dashboard), do: [Server.Repo, Server.Dashboard]

  def children(:game) do
    [
      # The DB first: the endpoint accepts connections the instant it starts, so a channel could
      # query immediately — the Repo must already be up.
      Server.Repo,
      # Live fan-out between connections; both the presence roster and the ~20 Hz state relay ride
      # on it.
      {Phoenix.PubSub, name: Server.PubSub},
      # The roster, as a CRDT (must start after PubSub, which it broadcasts diffs over).
      Server.Presence,
      # Multi-world: one Server.World process per world_id, started on demand under this
      # DynamicSupervisor and addressed through this (node-local) Registry.
      {Registry, keys: :unique, name: Server.WorldRegistry},
      {DynamicSupervisor, strategy: :one_for_one, name: Server.WorldSupervisor},
      # One-off home invites: short-lived, one-visit passes (FR-3). Transient by design.
      Server.HomePasses,
      # Felled trees and taken pickups, shared per world until they grow back (Server.Harvest).
      Server.Harvest,
      # Dozewood's lamps, lit for everyone in a world until they dim (Server.Lamps).
      Server.Lamps,
      # What somebody ate or drank, for a while (Server.Effects).
      Server.Effects,
      # The bait on everybody's line (Server.Tackle).
      Server.Tackle,
      # The watering can's flowers, per world until they fade (Server.Blooms).
      Server.Blooms,
      # Dozewood's lantern-whale, left over the wood for a while by a finished shared dream (Server.DreamStays).
      Server.DreamStays,
      # Dozewood's Night Garden: each world's shared bed, persisted (Server.GardenBed; the rules are Server.Garden).
      Server.GardenBed,
      # Dozewood's Nooks: who has made which hollow theirs, and how it's furnished (Server.NookWood; rules Server.Nooks).
      Server.NookWood,
      # Ohmstead's ribbon boards, shared per world (Server.Circuit).
      Server.Circuit,
      # Lingerlong's wishing fountain: every world's wish count, cached and written out (Server.Wishes).
      Server.Wishes,
      # Counts wrong "Link a device" codes, per IP and overall (Server.LinkThrottle).
      Server.LinkThrottle,
      # The HTTP/WebSocket listener (Phoenix Channels over Bandit). Bind/port come from config.
      Server.Endpoint
    ]
  end

  # Tell Phoenix to refresh the endpoint config on a hot code upgrade.
  @impl true
  def config_change(changed, _new, removed) do
    if Application.get_env(:server, :role, :game) == :game, do: Server.Endpoint.config_change(changed, removed)
    :ok
  end
end

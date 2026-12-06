defmodule Server.WorldHook do
  @moduledoc """
  THE WORLD KIT's server seam (docs/world-kit.md, "Your own world director"): a world that needs a channel message
  of its own adds ONE new module, and touches no shared file. The channel finds it by the world's spec core
  `world_id` (the short name at the top of every seed, "dozewood", "ebbmere", ...) and hands it every event the
  client sends as `"w:<name>"` (Net.send_world on the client).

      defmodule Server.Worlds.Ebbmere do
        use Server.WorldHook, world: "ebbmere"

        @impl true
        def handle("ring_bell", _payload, ctx) do
          if ctx.pos && Server.WorldHook.near?(ctx.pos, {400, 120}, 60),
            do: [{:broadcast, "bell", %{by: ctx.user_id}}],
            else: [{:push, "bell_refused", %{reason: "away"}}]
        end
      end

  `handle/3` gets the event name (without "w:"), the client's payload (untrusted: check everything) and `ctx`:

    * `user_id`, `world_id` (the live world's UUID), `core` (the spec core), `name` (the player's generated name);
    * `pos`: the server's own last-known `[x, y]` for this player (or nil), never the client's word;
    * `state`: this hook's own per-player map for this visit (starts `%{}`), `now`: monotonic ms.

  It returns a list of actions, done in order: `{:push, event, map}` (to this player), `{:broadcast, event, map}`
  (everyone in the world, this player too), `{:broadcast_from, event, map}` (everyone else), `{:state, map}` (replace
  `state`), `:inventory` (push this player's bag again, after a hook took or gave an item), `:hotbar` (push this player's hotbar again, after a hook put an item on it or took one off with `Server.Hotbar`). Every pushed event goes out as `"w:<event>"`, which the client hands to `Net.world_event`. Anything that
  pays goes through `Server.Economy` with a correlation id (see `Server.DailyFinds` for the pattern), and every handler
  should pace itself (keep the last time in `state`).

  `join/1` (optional) returns actions run once when the player joins the world (after its usual pushes): a newcomer
  told what is shared right now. Its `state` is the first.
  """

  @type action ::
          {:push, String.t(), map()}
          | {:broadcast, String.t(), map()}
          | {:broadcast_from, String.t(), map()}
          | {:state, map()}
          | :inventory
          | :hotbar

  @callback world() :: String.t()
  @callback handle(event :: String.t(), payload :: map(), ctx :: map()) :: [action]
  @callback join(ctx :: map()) :: [action]
  @optional_callbacks join: 1

  defmacro __using__(opts) do
    world = Keyword.fetch!(opts, :world)

    quote do
      @behaviour Server.WorldHook
      @impl true
      def world, do: unquote(world)
      @doc false
      def __world_hook__, do: true
    end
  end

  @doc "The hook module for a spec core (by its `world_id` name), or nil."
  @spec for_core(map() | nil) :: module() | nil
  def for_core(%{"world_id" => name}) when is_binary(name), do: Map.get(registry(), name)
  def for_core(_core), do: nil

  @doc "Every hook module, by world name (found among the app's modules once, then cached)."
  @spec registry() :: %{String.t() => module()}
  def registry do
    case :persistent_term.get({__MODULE__, :registry}, nil) do
      nil ->
        found =
          for m <- Application.spec(:server, :modules) || [],
              Code.ensure_loaded?(m),
              function_exported?(m, :__world_hook__, 0),
              into: %{},
              do: {m.world(), m}

        :persistent_term.put({__MODULE__, :registry}, found)
        found

      found ->
        found
    end
  end

  @doc "Whether `pos` ([x, y] or nil) is within `r` of `{x, y}`."
  @spec near?(list() | nil, {number(), number()}, number()) :: boolean()
  def near?([px, py], {x, y}, r) when is_number(px) and is_number(py), do: (px - x) * (px - x) + (py - y) * (py - y) <= r * r
  def near?(_pos, _at, _r), do: false

  @doc "Whether an event name is one a hook may be sent (`w:` stripped): short, lower_snake_case."
  @spec valid_event?(term()) :: boolean()
  def valid_event?(e) when is_binary(e), do: Regex.match?(~r/^[a-z][a-z0-9_]{0,31}$/, e)
  def valid_event?(_), do: false
end

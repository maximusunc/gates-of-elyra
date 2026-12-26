defmodule Server.ItemHook do
  @moduledoc """
  THE SHOPS KIT's server seam for an item that DOES something (docs/shops-kit.md): one module per kind of use, found by
  name, so no shared file grows a line per item. The channel hands it every event the client sends as `"i:<use>:<event>"`
  (`Net.send_item(use, event, payload)`), in any world.

      defmodule Server.Items.Hammer do
        use Server.ItemHook, use: "hammer"

        @impl true
        def handle("strike", %{"rock" => i}, ctx), do: ...
      end

  The same contract as `Server.WorldHook`: `handle/3` gets the event, the client's payload (untrusted: check everything) and
  `ctx` (`user_id`, `world_id`, `core`, `name`, `pos` as the server knows it, `state` (this hook's own map for this visit), `now`
  (monotonic ms)), and returns the same actions; what it pushes arrives at the client as `Net.item_event(use, event, payload)`.
  One more action, `{:harvested, id, left_ms}`, tells everyone in this world that something is taken until it grows back
  (after `Server.Harvest.take/3`), exactly as a felled tree is.

  `join/1` (optional) runs when a player enters any world.

  The helpers every tool needs are here: `holds?/2`, `allowed?/2`, `paced/3`.
  """

  @callback item_use() :: String.t()
  @callback handle(event :: String.t(), payload :: map(), ctx :: map()) :: list()
  @callback join(ctx :: map()) :: list()
  @optional_callbacks join: 1

  defmacro __using__(opts) do
    use_name = Keyword.fetch!(opts, :use)

    quote do
      @behaviour Server.ItemHook
      import Server.ItemHook, only: [holds?: 2, allowed?: 2, paced: 3, give: 4]
      @impl true
      def item_use, do: unquote(use_name)
      @doc false
      def __item_hook__, do: true
    end
  end

  @doc "Every item hook, by its `use` (found among the app's modules once, then cached)."
  def registry do
    case :persistent_term.get({__MODULE__, :registry}, nil) do
      nil ->
        found =
          for m <- Application.spec(:server, :modules) || [],
              Code.ensure_loaded?(m),
              function_exported?(m, :__item_hook__, 0),
              into: %{},
              do: {m.item_use(), m}

        :persistent_term.put({__MODULE__, :registry}, found)
        found

      found ->
        found
    end
  end

  @doc "`\"hammer:strike\"` as `{hook module, \"hammer\", \"strike\"}`, or nil."
  def parse(rest) do
    with [name, event] <- String.split(rest, ":", parts: 2),
         m when m != nil <- registry()[name],
         true <- Server.WorldHook.valid_event?(event) do
      {m, name, event}
    else
      _ -> nil
    end
  end

  @doc "Whether the player owns the item (by its key)."
  def holds?(user_id, key) do
    case Server.Catalog.id(key) do
      nil -> false
      id -> Server.Economy.owned_quantity(user_id, id) > 0
    end
  end

  @doc "Whether this world lets an item be used: yes, unless its spec's `items_off` names its `use`."
  def allowed?(core, use), do: use not in List.wrap(is_map(core) && core["items_off"])

  @doc "Whether `gap` ms have passed since this player last did `key` (kept in the hook's own `state`)."
  def paced(ctx, key, gap) do
    last = Map.get(ctx.state, key)
    last == nil or ctx.now - last >= gap
  end

  @doc "Give a player some of an item by key, ledgered: `{:ok, how many they have now}`."
  def give(user_id, key, n, source) do
    id = Server.Catalog.id(key) || Server.WorldItems.ids([key])[key]
    {:ok, _} = Server.Economy.grant_stack(user_id, id, n, txn_type: "gather", context: %{"source" => source})
    {:ok, Server.Economy.owned_quantity(user_id, id)}
  end
end

defmodule Server.Worlds.Lingerlong do
  @moduledoc """
  LINGERLONG's own server hook (docs/world-kit.md, "Your own world director"; docs/worlds/lingerlong.md): THE BAR.
  The lounge's bartender pours a short list of the lounge's own drinks (the spec's `lingerlong.bar.drinks`, each a
  world item of category "drink", `Server.WorldItems`). A drink costs a coin or two; one of them is TODAY'S SPECIAL
  (`special/2`, a pure function of the UTC day, held to the same vectors as the client's DayClock.shuffle), a coin
  cheaper. Nobody is turned away: if you can't pay, the bartender puts it on the house. A drink goes in your hand
  (your hotbar), you sit anywhere and sip it (`Server.Tea.sip/2`, the channel's `sip_tea` with the drink's key, which
  works in every world).

    * `order` `%{"key" => drink}`: standing within `reach` of the bar (the server's own last-known position), paced,
      a drink on the list. The coins (if any) and the drink go in ONE ledgered transaction. Answers `order_ok`
      `%{key, paid, balance, special}` then the inventory and hotbar; everyone else in the world hears `ordered`
      `%{by, key}` (the bartender pours for them too). Refusals: `order_refused` `%{reason}`: "away", "too_soon",
      "unknown".

  `join/1` tells a newcomer today's special (`bar_state` `%{special, day}`).
  """
  use Server.WorldHook, world: "lingerlong"

  alias Server.{Economy, Hotbar, Repo, WorldItems}

  @currency "coins"
  @order_gap_ms 900

  # ── pure rules ──────────────────────────────────────────────────────────────────────────────────────

  @doc "The bar (`lingerlong.bar`) of a spec core, or nil: `%{at, reach, drinks: [%{key, price}], salt}`."
  @spec bar(map() | nil) :: map() | nil
  def bar(core) when is_map(core) do
    case get_in(core, ["lingerlong", "bar"]) do
      %{"at" => [x, y], "drinks" => drinks} = b when is_number(x) and is_number(y) and is_list(drinks) ->
        list =
          for %{"key" => k} = d <- drinks, is_binary(k), do: %{key: k, price: price(d["price"])}

        if list == [],
          do: nil,
          else: %{at: {x, y}, reach: num(b["reach"], 150), drinks: list, salt: int(b["salt"], 0)}

      _ ->
        nil
    end
  end

  def bar(_core), do: nil

  @doc "Today's special: the key of one drink on the list for a UTC `day` (DayClock.shuffle, one a day)."
  @spec special(integer(), map() | nil) :: String.t() | nil
  def special(_day, nil), do: nil

  def special(day, %{drinks: drinks, salt: salt}) do
    case Server.DayClock.shuffle(day, length(drinks), 1, salt) do
      [i] -> Enum.at(drinks, i).key
      _ -> nil
    end
  end

  @doc "What a drink costs today: its price, a coin less if it's the special (never under 0)."
  @spec price_today(map(), String.t() | nil) :: non_neg_integer()
  def price_today(%{key: k, price: p}, special), do: if(k == special, do: max(p - 1, 0), else: p)

  # ── the hook ────────────────────────────────────────────────────────────────────────────────────────

  @impl true
  def join(ctx) do
    day = Server.DayClock.today()

    case bar(ctx.core) do
      nil -> []
      b -> [{:push, "bar_state", %{special: special(day, b), day: day}}]
    end
  end

  @impl true
  def handle("order", payload, ctx) do
    b = bar(ctx.core)
    key = if is_map(payload), do: payload["key"], else: nil
    drink = b && Enum.find(b.drinks, &(&1.key == key))
    last = Map.get(ctx.state, :last_order)

    cond do
      drink == nil ->
        [{:push, "order_refused", %{reason: "unknown"}}]

      last != nil and ctx.now - last < @order_gap_ms ->
        [{:push, "order_refused", %{reason: "too_soon"}}]

      not Server.WorldHook.near?(ctx.pos, b.at, b.reach) ->
        [{:push, "order_refused", %{reason: "away"}}, {:state, Map.put(ctx.state, :last_order, ctx.now)}]

      true ->
        state = Map.put(ctx.state, :last_order, ctx.now)
        today = special(Server.DayClock.today(), b)

        case pour(ctx.user_id, drink, price_today(drink, today)) do
          {:ok, out} ->
            [
              {:push, "order_ok", Map.put(out, :special, drink.key == today)},
              :inventory,
              :hotbar,
              {:broadcast_from, "ordered", %{by: ctx.user_id, key: drink.key}},
              {:state, state}
            ]

          {:error, _} ->
            [{:push, "order_refused", %{reason: "unknown"}}, {:state, state}]
        end
    end
  end

  def handle(_event, _payload, _ctx), do: []

  # The coins (what you can pay of the price: the rest is on the house) and the drink, in one transaction.
  defp pour(user_id, drink, price) do
    case Map.get(WorldItems.ids([drink.key]), drink.key) do
      nil ->
        {:error, :unknown}

      item_id ->
        cid = Ecto.UUID.generate()
        opts = [txn_type: "purchase", context: %{"source" => "lingerlong_bar", "drink" => drink.key}, correlation_id: cid]

        Repo.transaction(fn ->
          paid = min(price, Economy.balance(user_id, @currency))

          if paid > 0 do
            case Economy.sink_currency(user_id, @currency, paid, opts) do
              {:ok, _} -> :ok
              {:error, reason} -> Repo.rollback(reason)
            end
          end

          case Economy.grant_stack(user_id, item_id, 1, opts) do
            {:ok, _} -> :ok
            {:error, reason} -> Repo.rollback(reason)
          end

          Hotbar.place(user_id, item_id)
          %{key: drink.key, paid: paid, price: price, balance: Economy.balance(user_id, @currency)}
        end)
    end
  end

  defp price(p) when is_integer(p) and p >= 0 and p <= 20, do: p
  defp price(_), do: 2

  defp num(v, _default) when is_number(v), do: v
  defp num(_v, default), do: default

  defp int(v, _default) when is_integer(v), do: v
  defp int(_v, default), do: default
end

defmodule Server.Items.Dev do
  @moduledoc """
  For trying the shops without gathering for a week: `i:dev:stock` gives some of everything the shops ask for, and 500 coins.
  Only on a server that says so (`config :server, dev_tools: true`: the dev one, or `DEV_TOOLS=1`); anywhere else it answers no.
  And only for a player who may use Developer mode (`Server.Accounts.developer?/1`).
  """
  use Server.ItemHook, use: "dev"
  alias Server.{Accounts, Economy, Shops, WorldItems}

  @impl true
  def handle("stock", _payload, ctx) do
    if Application.get_env(:server, :dev_tools, false) and Accounts.developer?(ctx.user_id) do
      keys = for {_, s} <- Shops.all(), e <- s["entries"], {k, _} <- e["needs"] || %{}, uniq: true, do: k
      for {_k, id} <- WorldItems.ids(keys), do: Economy.grant_stack(ctx.user_id, id, 20, txn_type: "reward", context: %{"source" => "dev"})
      {:ok, balance} = Economy.grant_currency(ctx.user_id, "coins", 500, txn_type: "reward", context: %{"source" => "dev"})
      [{:push, "stocked", %{balance: balance}}, :inventory]
    else
      [{:push, "refused", %{reason: "not_here"}}]
    end
  end

  def handle(_event, _payload, _ctx), do: []
end

defmodule Server.Look do
  @moduledoc """
  A player's LOOK for the rig (docs/player-appearance-design.md, "Player revamp", step 3): kind, style, the five
  sliders, features, clothes and colours, one flat map the client's `PlayerStudio` draws.

  The server decides what a look may be. Every look is cleaned by the rules in `priv/rig/options.json` (an
  identical copy of the client's `data/rig/options.json`, held equal by a test) before it is stored or shown to
  anyone: a missing field, a wrong type or an unknown choice takes its default; sliders are clamped; a colour must
  be `#rrggbb` (any colour; an optional one may be `""`, none); a locked kind or style the player hasn't unlocked
  takes the default; unknown fields are dropped. The client's `PlayerLook` does the same, and both are held to the
  same vectors (`gates-of-elyra/tests/world_fixtures/look_vectors.json`).

  Ownership: `look_unlocks` rows ("kind:dino", "style:inked"). Nothing is locked yet (the rules' `locked` lists
  are empty), so every look is allowed; `unlock/2` is there for step 6.
  """
  import Ecto.Query
  alias Server.Repo

  defmodule Stored do
    @moduledoc false
    use Ecto.Schema

    @primary_key {:user_id, :binary_id, autogenerate: false}
    schema "player_looks" do
      field(:data, :map, default: %{})
      timestamps(type: :utc_datetime_usec)
    end
  end

  defmodule Unlock do
    @moduledoc false
    use Ecto.Schema

    @primary_key false
    schema "look_unlocks" do
      field(:user_id, :binary_id, primary_key: true)
      field(:unlock, :string, primary_key: true)
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end
  end

  @rules_path "priv/rig/options.json"
  @external_resource Path.join(__DIR__, "../../" <> @rules_path)
  @rules Path.join(__DIR__, "../../" <> @rules_path) |> File.read!() |> Jason.decode!()

  @doc "The rules (`priv/rig/options.json`), read at compile time."
  @spec rules() :: map()
  def rules, do: @rules

  @doc "The default look (what a brand-new player starts as)."
  @spec defaults() :: map()
  def defaults, do: @rules["defaults"]

  @doc "True for `#rrggbb` (hex, either case)."
  @spec colour?(term()) :: boolean()
  def colour?(<<"#", hex::binary-size(6)>>), do: String.match?(hex, ~r/\A[0-9a-fA-F]{6}\z/)
  def colour?(_), do: false

  @doc """
  Clean a look. `unlocks` are the player's "kind:dino" strings; `locked` stands in for the rules' lock lists
  when given (tests).
  """
  @spec clean(term(), [String.t()], map() | nil) :: map()
  def clean(look, unlocks \\ [], locked \\ nil)

  def clean(look, unlocks, locked) when is_map(look) do
    d = defaults()
    locked = locked || @rules["locked"]

    choices =
      Map.new(@rules["choices"], fn {field, allowed} ->
        v = look[field]

        ok =
          is_binary(v) and v in allowed and
            not (v in Map.get(locked, field, []) and "#{field}:#{v}" not in unlocks)

        {field, if(ok, do: v, else: d[field])}
      end)

    sliders =
      Map.new(@rules["sliders"], fn {field, [lo, hi]} ->
        v = look[field]

        {field,
         if(is_number(v), do: (v * 1.0) |> max(lo * 1.0) |> min(hi * 1.0), else: d[field] * 1.0)}
      end)

    colours =
      Map.new(@rules["colours"], fn field ->
        v = look[field]
        {field, if(colour?(v), do: String.downcase(v), else: d[field])}
      end)

    optional =
      Map.new(@rules["optional_colours"], fn field ->
        v = look[field]

        {field,
         cond do
           colour?(v) -> String.downcase(v)
           v == "" -> ""
           true -> d[field]
         end}
      end)

    flags =
      Map.new(@rules["flags"], fn field ->
        v = look[field]
        {field, if(is_boolean(v), do: v, else: d[field])}
      end)

    choices |> Map.merge(sliders) |> Map.merge(colours) |> Map.merge(optional) |> Map.merge(flags)
  end

  def clean(_look, unlocks, locked), do: clean(%{}, unlocks, locked)

  @doc "The player's stored look, or the default (cleaned against today's rules, so it's always valid)."
  @spec get(Ecto.UUID.t()) :: map()
  def get(user_id) when is_binary(user_id) do
    case Repo.get(Stored, user_id) do
      nil -> clean(%{})
      %Stored{data: data} -> clean(data, unlocks(user_id))
    end
  end

  @doc "Clean and store a look; returns the look as stored."
  @spec put(Ecto.UUID.t(), term()) :: {:ok, map()} | {:error, Ecto.Changeset.t()}
  def put(user_id, look) when is_binary(user_id) do
    data = clean(look, unlocks(user_id))

    %Stored{user_id: user_id, data: data}
    |> Repo.insert(on_conflict: {:replace, [:data, :updated_at]}, conflict_target: :user_id)
    |> case do
      {:ok, _} -> {:ok, data}
      error -> error
    end
  end

  @doc "What the player owns (\"kind:dino\", \"style:inked\")."
  @spec unlocks(Ecto.UUID.t()) :: [String.t()]
  def unlocks(user_id) when is_binary(user_id) do
    Repo.all(from(u in Unlock, where: u.user_id == ^user_id, select: u.unlock))
  end

  @doc "Give the player a kind or style (\"kind:dino\"). Idempotent."
  @spec unlock(Ecto.UUID.t(), String.t()) :: :ok
  def unlock(user_id, what) when is_binary(user_id) and is_binary(what) do
    Repo.insert!(%Unlock{user_id: user_id, unlock: what}, on_conflict: :nothing)
    :ok
  end
end

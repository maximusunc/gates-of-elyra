defmodule Server.Worlds.DhSnowman do
  @moduledoc """
  A SNOWMAN TO BUILD in DRIFTHALLOW (docs/worlds/drifthallow.md): its pure rules, the twin of the client's DhSnowman
  (gates-of-elyra/scripts/world/dh_snowman.gd), held to the same vectors (server/test/drifthallow_living_test.exs and
  tests/test_dh_snowman.gd).

  A snowman has `steps` (0..5) and `left_ms` (how long it stands yet). After each step it stands `idle_s` (unfinished)
  or `stand_s` (finished); in the last `fade_s` of that it slumps back into the snow. A touch is a "step" (the next
  one, or the first on an untouched patch), a "pat" (a finished one, slumping: its full time again) or "none".
  """

  @steps 5

  def steps, do: @steps

  @doc "How long a snowman with `steps` stands after its last step (ms)."
  @spec life_ms(integer(), map()) :: non_neg_integer()
  def life_ms(steps, _cfg) when steps <= 0, do: 0

  def life_ms(steps, cfg) do
    {key, d} = if steps >= @steps, do: {"stand_s", 1500}, else: {"idle_s", 600}
    round(num(cfg[key], d) * 1000)
  end

  @doc "How far it has slumped with `left_ms` to go: 0.0 standing .. 1.0 gone."
  @spec slump(integer(), map()) :: float()
  def slump(left_ms, _cfg) when left_ms <= 0, do: 1.0

  def slump(left_ms, cfg) do
    fade = max(1.0, num(cfg["fade_s"], 240) * 1000.0)
    (1.0 - left_ms / fade) |> max(0.0) |> min(1.0)
  end

  @doc "What a touch does now: \"step\", \"pat\" or \"none\"."
  @spec action(integer(), integer(), map()) :: String.t()
  def action(steps, left_ms, cfg) do
    cond do
      steps <= 0 or left_ms <= 0 or steps < @steps -> "step"
      slump(left_ms, cfg) > 0.0 -> "pat"
      true -> "none"
    end
  end

  defp num(v, _d) when is_number(v), do: v * 1.0
  defp num(_v, d), do: d * 1.0
end

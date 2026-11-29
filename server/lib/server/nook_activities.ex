defmodule Server.NookActivities do
  @moduledoc """
  YOUR NOOK's ACTIVITIES (Dozewood, docs/dozewood-replay-design.md, "Nook activities, as built"): sitting in your own
  nook you can settle in and read one of the wood's storybooks, and more. What you are doing is relayed to everyone in
  the world in your identity (`activity`), so their screen draws it: one short string, the kind and up to two details,
  ":"-separated ("read:lamp_round").

  This module is the RULES, pure (no Ecto, no Phoenix), tested on its own (test/nook_activities_test.exs).
  """

  @kinds ["read", "knit", "whittle", "watch"]
  @max_len 40
  @max_part 16

  @doc "The kinds of activity."
  def kinds, do: @kinds

  @doc """
  A relayed activity, checked (it comes from the client, so it's untrusted): the string if it is a known kind followed
  by at most two parts of `[a-z0-9_]` (1..16 each), 40 bytes at most; else nil. The client's `NookActivities.valid`
  is the same rule.
  """
  @spec activity(term()) :: String.t() | nil
  def activity(s) when is_binary(s) and byte_size(s) in 1..@max_len do
    case String.split(s, ":") do
      [kind | parts] when kind in @kinds and length(parts) <= 2 ->
        if Enum.all?(parts, &part?/1), do: s, else: nil

      _ ->
        nil
    end
  end

  def activity(_), do: nil

  defp part?(p), do: byte_size(p) in 1..@max_part and Regex.match?(~r/\A[a-z0-9_]+\z/, p)
end

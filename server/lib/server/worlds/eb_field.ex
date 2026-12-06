defmodule Server.Worlds.EbField do
  @moduledoc """
  Ebbmere's baked SEABED read on the server: the twin of the client's `TideField.elev_at`
  (gates-of-elyra/scripts/world/tide_field.gd), the same 16-bit grid from the spec's `tide.field`, read bilinearly
  between cell centres. The world hook asks it where the water's edge is when a message bottle is sent
  (`Server.Worlds.Ebbmere`, `bottle_send`). Held to the client's numbers in server/test/ebbmere_test.exs.

  The grid is decoded once per spec and kept in `:persistent_term` (it never changes while the server runs).
  """

  @doc "The decoded grid of a `tide.field` block: `%{ox, oy, cell, w, h, bin}`, or nil when it isn't a 16-bit field."
  @spec from_spec(map() | nil) :: map() | nil
  def from_spec(%{"data" => data, "w" => w, "h" => h} = field) when is_binary(data) and is_integer(w) and is_integer(h) do
    key = {__MODULE__, :erlang.phash2(data), w, h}

    case :persistent_term.get(key, nil) do
      nil ->
        decoded = decode(field, data, w, h)
        if decoded, do: :persistent_term.put(key, decoded)
        decoded

      found ->
        found
    end
  end

  def from_spec(_), do: nil

  defp decode(field, data, w, h) do
    with 16 <- Map.get(field, "bits", 8),
         {:ok, bin} <- Base.decode64(data),
         true <- byte_size(bin) == w * h * 2 do
      [ox, oy] =
        case field["origin"] do
          [x, y] when is_number(x) and is_number(y) -> [x * 1.0, y * 1.0]
          _ -> [0.0, 0.0]
        end

      cell = if is_number(field["cell"]) and field["cell"] > 0, do: field["cell"] * 1.0, else: 16.0
      %{ox: ox, oy: oy, cell: cell, w: w, h: h, bin: bin}
    else
      _ -> nil
    end
  end

  @doc "Elevation (0..1) at world point `[x, y]`: bilinear between cell centres, clamped at the grid's edge; 1.0 without a grid."
  @spec elev_at(map() | nil, list()) :: float()
  def elev_at(nil, _p), do: 1.0

  def elev_at(f, [x, y]) when is_number(x) and is_number(y) do
    fx = (x - f.ox) / f.cell - 0.5
    fy = (y - f.oy) / f.cell - 0.5
    x0 = floor(fx)
    y0 = floor(fy)
    tx = fx - x0
    ty = fy - y0
    top = lerp(at(f, x0, y0), at(f, x0 + 1, y0), tx)
    bottom = lerp(at(f, x0, y0 + 1), at(f, x0 + 1, y0 + 1), tx)
    lerp(top, bottom, ty)
  end

  def elev_at(_f, _p), do: 1.0

  defp lerp(a, b, t), do: a + (b - a) * t

  defp at(f, x, y) do
    i = min(max(y, 0), f.h - 1) * f.w + min(max(x, 0), f.w - 1)
    <<v::unsigned-big-16>> = binary_part(f.bin, i * 2, 2)
    v / 65535.0
  end
end

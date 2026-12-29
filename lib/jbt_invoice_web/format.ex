defmodule JbtInvoiceWeb.Format do
  @moduledoc "How money and dates are written on screen and on invoices."

  @doc """
  Pounds with thousands separators: "£1,250.50".

  With `pence: false` whole amounts are written without pence: "£400".
  """
  def money(%Decimal{} = amount, opts \\ []) do
    [pounds, pence] =
      amount
      |> Decimal.abs()
      |> Decimal.round(2)
      |> Decimal.to_string(:normal)
      |> String.split(".")

    pounds = String.replace(pounds, ~r/\B(?=(\d{3})+$)/, ",")
    sign = if Decimal.negative?(amount), do: "-", else: ""

    if Keyword.get(opts, :pence, true),
      do: "#{sign}£#{pounds}.#{pence}",
      else: "#{sign}£#{pounds}"
  end

  @doc "A date the British way: 24/12/2026."
  def date(nil), do: ""
  def date(%Date{} = date), do: Calendar.strftime(date, "%d/%m/%Y")

  @doc "A rate without trailing zeros: 20 or 17.5."
  def rate(%Decimal{} = rate), do: rate |> Decimal.normalize() |> Decimal.to_string(:normal)
end

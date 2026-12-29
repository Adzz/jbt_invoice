defmodule JbtInvoice.Billing.LineItem do
  use Ecto.Schema
  import Ecto.Changeset

  @max_price Decimal.new("9999999999.99")

  schema "line_items" do
    field :position, :integer, default: 0
    field :description, :string
    field :work_date, :date
    field :price, :decimal

    belongs_to :invoice, JbtInvoice.Billing.Invoice

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(line_item, attrs, position \\ 0) do
    line_item
    |> cast(tidy_price(attrs), [:description, :work_date, :price])
    |> change(position: position)
    |> validate_price()
  end

  @doc "Checks a price has no more than two decimal places and is not absurdly large."
  def validate_price(changeset) do
    validate_change(changeset, :price, fn :price, price ->
      cond do
        Decimal.scale(price) > 2 -> [price: "can have at most two decimal places"]
        Decimal.gt?(Decimal.abs(price), @max_price) -> [price: "is too large"]
        true -> []
      end
    end)
  end

  @doc "Lets prices be typed as \"£1,250.50\" as well as \"1250.50\"."
  def tidy_price(%{"price" => price} = attrs) when is_binary(price),
    do: Map.put(attrs, "price", tidy(price))

  def tidy_price(%{price: price} = attrs) when is_binary(price),
    do: Map.put(attrs, :price, tidy(price))

  def tidy_price(attrs), do: attrs

  defp tidy(price) do
    price = String.replace(price, ~r/[£\s]/u, "")

    if Regex.match?(~r/^-?\d{1,3}(,\d{3})+(\.\d+)?$/, price),
      do: String.replace(price, ",", ""),
      else: price
  end
end

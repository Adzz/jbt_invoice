defmodule JbtInvoice.Quotes.QuoteItem do
  @moduledoc """
  One row of a quote.

  A `"section"` is a piece of work: an optional bold heading, the description,
  and an optional price. A `"totals"` row prints the subtotal, VAT and total of
  the sections above it and ends the page. A `"page_break"` row ends the page
  without totals.
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias JbtInvoice.Billing.LineItem

  @kinds ~w(section totals page_break)

  schema "quote_items" do
    field :position, :integer, default: 0
    field :kind, :string, default: "section"
    field :heading, :string
    field :body, :string
    field :price, :decimal

    belongs_to :quote, JbtInvoice.Quotes.Quote

    timestamps(type: :utc_datetime)
  end

  def kinds, do: @kinds

  @doc false
  def changeset(item, attrs, position \\ 0) do
    item
    |> cast(LineItem.tidy_price(attrs), [:kind, :heading, :body, :price])
    |> change(position: position)
    |> validate_inclusion(:kind, @kinds)
    |> LineItem.validate_price()
  end
end

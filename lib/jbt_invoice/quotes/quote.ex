defmodule JbtInvoice.Quotes.Quote do
  use Ecto.Schema
  import Ecto.Changeset

  alias JbtInvoice.Quotes.QuoteItem

  schema "quotes" do
    field :number, :string
    field :issued_on, :date
    field :client, :string
    field :vat_enabled, :boolean, default: true
    field :vat_rate, :decimal, default: Decimal.new("20")
    field :terms, :string
    field :terms_enabled, :boolean, default: false

    has_many :items, QuoteItem, on_replace: :delete, preload_order: [asc: :position]

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(quote, attrs) do
    quote
    |> cast(attrs, [:number, :issued_on, :client, :vat_enabled, :vat_rate, :terms, :terms_enabled])
    |> update_change(:number, &trim/1)
    |> update_change(:client, &trim/1)
    |> validate_required([:number, :issued_on, :client, :vat_rate])
    |> validate_number(:vat_rate, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> cast_assoc(:items,
      with: &QuoteItem.changeset/3,
      sort_param: :items_sort,
      drop_param: :items_drop
    )
    |> unsafe_validate_unique(:number, JbtInvoice.Repo,
      message: "is already used by another quote"
    )
    |> unique_constraint(:number, message: "is already used by another quote")
  end

  defp trim(nil), do: nil
  defp trim(value), do: String.trim(value)
end

defmodule JbtInvoice.Billing.Invoice do
  use Ecto.Schema
  import Ecto.Changeset

  alias JbtInvoice.Billing.LineItem

  schema "invoices" do
    field :number, :string
    field :issued_on, :date
    field :client, :string
    field :address, :string
    field :vat_enabled, :boolean, default: true
    field :vat_rate, :decimal, default: Decimal.new("20")

    has_many :line_items, LineItem, on_replace: :delete, preload_order: [asc: :position]

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(invoice, attrs) do
    invoice
    |> cast(attrs, [:number, :issued_on, :client, :address, :vat_enabled, :vat_rate])
    |> update_change(:number, &trim/1)
    |> update_change(:client, &trim/1)
    |> validate_required([:number, :issued_on, :client, :vat_rate])
    |> validate_number(:vat_rate, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> cast_assoc(:line_items,
      with: &LineItem.changeset/3,
      sort_param: :line_items_sort,
      drop_param: :line_items_drop
    )
    |> unsafe_validate_unique(:number, JbtInvoice.Repo,
      message: "is already used by another invoice"
    )
    |> unique_constraint(:number, message: "is already used by another invoice")
  end

  defp trim(nil), do: nil
  defp trim(value), do: String.trim(value)
end

defmodule JbtInvoice.Billing.BusinessDetails do
  use Ecto.Schema
  import Ecto.Changeset

  @fields [
    :company,
    :signoff,
    :address_line1,
    :address_line2,
    :phone,
    :email,
    :website,
    :account_name,
    :account_number,
    :sort_code,
    :vat_number,
    :quote_terms
  ]

  schema "business_details" do
    field :company, :string
    field :signoff, :string
    field :address_line1, :string
    field :address_line2, :string
    field :phone, :string
    field :email, :string
    field :website, :string
    field :account_name, :string
    field :account_number, :string
    field :sort_code, :string
    field :vat_number, :string
    field :quote_terms, :string

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(details, attrs), do: cast(details, attrs, @fields)
end

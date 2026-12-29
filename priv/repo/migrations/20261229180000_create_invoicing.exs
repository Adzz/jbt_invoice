defmodule JbtInvoice.Repo.Migrations.CreateInvoicing do
  use Ecto.Migration

  def change do
    create table(:invoices) do
      add :number, :string, null: false
      add :issued_on, :date, null: false
      add :client, :string, null: false
      add :address, :text
      add :vat_enabled, :boolean, null: false, default: true
      add :vat_rate, :decimal, precision: 5, scale: 2, null: false, default: 20

      timestamps(type: :utc_datetime)
    end

    create unique_index(:invoices, [:number])

    create table(:line_items) do
      add :invoice_id, references(:invoices, on_delete: :delete_all), null: false
      add :position, :integer, null: false, default: 0
      add :description, :text
      add :work_date, :date
      add :price, :decimal, precision: 12, scale: 2

      timestamps(type: :utc_datetime)
    end

    create index(:line_items, [:invoice_id])

    # One row: the details printed on every invoice.
    create table(:business_details) do
      add :company, :string
      add :signoff, :string
      add :address_line1, :string
      add :address_line2, :string
      add :phone, :string
      add :email, :string
      add :website, :string
      add :account_name, :string
      add :account_number, :string
      add :sort_code, :string
      add :vat_number, :string

      timestamps(type: :utc_datetime)
    end
  end
end

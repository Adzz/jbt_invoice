defmodule JbtInvoice.Repo.Migrations.CreateQuotes do
  use Ecto.Migration

  def change do
    create table(:quotes) do
      add :number, :string, null: false
      add :issued_on, :date, null: false
      add :client, :string, null: false
      add :vat_enabled, :boolean, null: false, default: true
      add :vat_rate, :decimal, precision: 5, scale: 2, null: false, default: 20

      timestamps(type: :utc_datetime)
    end

    create unique_index(:quotes, [:number])

    # The rows of a quote, in order: sections of work, totals, and page breaks.
    create table(:quote_items) do
      add :quote_id, references(:quotes, on_delete: :delete_all), null: false
      add :position, :integer, null: false, default: 0
      add :kind, :string, null: false, default: "section"
      add :heading, :text
      add :body, :text
      add :price, :decimal, precision: 12, scale: 2

      timestamps(type: :utc_datetime)
    end

    create index(:quote_items, [:quote_id])
  end
end

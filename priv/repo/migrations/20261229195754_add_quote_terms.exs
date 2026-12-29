defmodule JbtInvoice.Repo.Migrations.AddQuoteTerms do
  use Ecto.Migration

  def change do
    # The standard terms, copied onto each new quote.
    alter table(:business_details) do
      add :quote_terms, :text
    end

    # A quote's own copy of the terms, printed on its last page when turned on.
    alter table(:quotes) do
      add :terms, :text
      add :terms_enabled, :boolean, null: false, default: false
    end
  end
end

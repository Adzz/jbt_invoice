# Loads the starting data: the business details and the invoices and quotes made before
# this app existed. Run with `mix run priv/repo/seeds.exs` (`mix setup` does it for you).
#
# It only fills in what is missing, so running it again changes nothing.

alias JbtInvoice.{Billing, Quotes, Repo}
alias JbtInvoice.Billing.Invoice
alias JbtInvoice.Quotes.Quote

seed_data = Path.join(__DIR__, "seed_data")
read = fn path -> path |> File.read!() |> Jason.decode!() end

details = Billing.get_business_details()

if is_nil(details.company) do
  {:ok, _} =
    seed_data
    |> Path.join("business.json")
    |> read.()
    |> Map.put("quote_terms", File.read!(Path.join(seed_data, "quote_terms.txt")))
    |> then(&Billing.update_business_details(details, &1))
end

if not Repo.exists?(Invoice) do
  for file <- seed_data |> Path.join("invoices/*.json") |> Path.wildcard() |> Enum.sort() do
    {:ok, _} = file |> read.() |> Billing.create_invoice()
  end
end

if not Repo.exists?(Quote) do
  for file <- seed_data |> Path.join("quotes/*.json") |> Path.wildcard() |> Enum.sort() do
    {:ok, _} = file |> read.() |> Quotes.create_quote()
  end
end

# Loads the starting data: the business details and the invoices made before
# this app existed. Run with `mix run priv/repo/seeds.exs` (`mix setup` does it for you).
#
# It only fills in what is missing, so running it again changes nothing.

alias JbtInvoice.{Billing, Repo}
alias JbtInvoice.Billing.Invoice

seed_data = Path.join(__DIR__, "seed_data")
read = fn path -> path |> File.read!() |> Jason.decode!() end

details = Billing.get_business_details()

if is_nil(details.company) do
  {:ok, _} =
    Billing.update_business_details(details, read.(Path.join(seed_data, "business.json")))
end

if not Repo.exists?(Invoice) do
  for file <- seed_data |> Path.join("invoices/*.json") |> Path.wildcard() |> Enum.sort() do
    {:ok, _} = file |> read.() |> Billing.create_invoice()
  end
end

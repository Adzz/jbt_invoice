defmodule JbtInvoice.Repo do
  use Ecto.Repo,
    otp_app: :jbt_invoice,
    adapter: Ecto.Adapters.Postgres
end

defmodule JbtInvoiceWeb.InvoiceController do
  use JbtInvoiceWeb, :controller

  alias JbtInvoice.Billing

  @doc "The printable invoice."
  def show(conn, %{"id" => id}) do
    invoice = Billing.get_invoice!(id)

    render(conn, :show,
      page_title: "Invoice #{invoice.number}",
      invoice: invoice,
      business: Billing.get_business_details(),
      totals: Billing.totals(invoice)
    )
  end
end

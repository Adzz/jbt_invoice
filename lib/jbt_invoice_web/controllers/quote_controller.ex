defmodule JbtInvoiceWeb.QuoteController do
  use JbtInvoiceWeb, :controller

  alias JbtInvoice.{Billing, Quotes}

  @doc "The printable quote."
  def show(conn, %{"id" => id}) do
    quote = Quotes.get_quote!(id)

    render(conn, :show,
      page_title: "Quote #{quote.number}",
      quote: quote,
      business: Billing.get_business_details(),
      parts: Quotes.parts(quote),
      terms: Quotes.printed_terms(quote)
    )
  end
end

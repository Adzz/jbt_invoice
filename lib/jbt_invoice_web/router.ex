defmodule JbtInvoiceWeb.Router do
  use JbtInvoiceWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {JbtInvoiceWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  scope "/", JbtInvoiceWeb do
    pipe_through :browser

    live "/", InvoiceLive.Index, :index
    live "/invoices/new", InvoiceLive.Form, :new
    live "/invoices/:id/edit", InvoiceLive.Form, :edit
    live "/business", BusinessLive, :edit

    # The printable invoice
    get "/invoices/:id", InvoiceController, :show

    live "/quotes", QuoteLive.Index, :index
    live "/quotes/new", QuoteLive.Form, :new
    live "/quotes/:id/edit", QuoteLive.Form, :edit

    # The printable quote
    get "/quotes/:id", QuoteController, :show
  end
end

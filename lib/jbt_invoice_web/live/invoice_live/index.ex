defmodule JbtInvoiceWeb.InvoiceLive.Index do
  use JbtInvoiceWeb, :live_view

  alias JbtInvoice.Billing
  alias JbtInvoiceWeb.Format

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(:page_title, "Invoices") |> assign_invoices()}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    invoice = Billing.get_invoice!(id)
    {:ok, _} = Billing.delete_invoice(invoice)

    {:noreply,
     socket |> put_flash(:info, "Invoice #{invoice.number} deleted") |> assign_invoices()}
  end

  defp assign_invoices(socket) do
    invoices =
      for invoice <- Billing.list_invoices(), do: {invoice, Billing.totals(invoice).total}

    assign(socket, :invoices, invoices)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="flex items-center justify-between gap-4">
        <h1 class="font-display text-4xl">Invoices</h1>
        <.button navigate={~p"/invoices/new"} variant="primary" id="new-invoice">New invoice</.button>
      </div>

      <p :if={@invoices == []} id="no-invoices" class="mt-10 text-base-content/70">
        No invoices yet. Make your first one with “New invoice”.
      </p>

      <div :if={@invoices != []} class="mt-6 overflow-x-auto">
        <table id="invoices" class="table">
          <thead>
            <tr>
              <th>Number</th>
              <th>Date</th>
              <th>Invoice for</th>
              <th class="text-right">Total</th>
              <th><span class="sr-only">Actions</span></th>
            </tr>
          </thead>
          <tbody>
            <tr
              :for={{invoice, total} <- @invoices}
              id={"invoice-#{invoice.id}"}
              class="hover:bg-base-200"
            >
              <td class="font-semibold">{invoice.number}</td>
              <td class="whitespace-nowrap">{Format.date(invoice.issued_on)}</td>
              <td>{invoice.client}</td>
              <td class="text-right tabular-nums">{Format.money(total)}</td>
              <td class="whitespace-nowrap text-right">
                <.link href={~p"/invoices/#{invoice}"} class="link link-primary mr-4">
                  View and print
                </.link>
                <.link navigate={~p"/invoices/#{invoice}/edit"} class="link mr-4">Edit</.link>
                <.link
                  phx-click="delete"
                  phx-value-id={invoice.id}
                  data-confirm={"Delete invoice #{invoice.number}? This cannot be undone."}
                  class="link text-error"
                >
                  Delete
                </.link>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </Layouts.app>
    """
  end
end

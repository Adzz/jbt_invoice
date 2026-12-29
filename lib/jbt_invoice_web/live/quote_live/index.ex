defmodule JbtInvoiceWeb.QuoteLive.Index do
  use JbtInvoiceWeb, :live_view

  alias JbtInvoice.Quotes
  alias JbtInvoiceWeb.Format

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket |> assign(:page_title, "Quotes") |> assign_quotes()}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    quote = Quotes.get_quote!(id)
    {:ok, _} = Quotes.delete_quote(quote)

    {:noreply, socket |> put_flash(:info, "Quote #{quote.number} deleted") |> assign_quotes()}
  end

  defp assign_quotes(socket) do
    quotes =
      for quote <- Quotes.list_quotes(),
          do: {quote, quote |> Quotes.parts() |> Quotes.grand_total()}

    assign(socket, :quotes, quotes)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="flex items-center justify-between gap-4">
        <h1 class="font-display text-4xl">Quotes</h1>
        <.button navigate={~p"/quotes/new"} variant="primary" id="new-quote">New quote</.button>
      </div>

      <p :if={@quotes == []} id="no-quotes" class="mt-10 text-base-content/70">
        No quotes yet. Make your first one with “New quote”.
      </p>

      <div :if={@quotes != []} class="mt-6 overflow-x-auto">
        <table id="quotes" class="table">
          <thead>
            <tr>
              <th>Number</th>
              <th>Date</th>
              <th>Quote for</th>
              <th class="text-right">Total</th>
              <th><span class="sr-only">Actions</span></th>
            </tr>
          </thead>
          <tbody>
            <tr
              :for={{quote, total} <- @quotes}
              id={"quote-#{quote.id}"}
              class="hover:bg-base-200"
            >
              <td class="font-semibold">{quote.number}</td>
              <td class="whitespace-nowrap">{Format.date(quote.issued_on)}</td>
              <td>{quote.client}</td>
              <td class="text-right tabular-nums">{Format.money(total)}</td>
              <td class="whitespace-nowrap text-right">
                <.link href={~p"/quotes/#{quote}"} class="link link-primary mr-4">
                  View and print
                </.link>
                <.link navigate={~p"/quotes/#{quote}/edit"} class="link mr-4">Edit</.link>
                <.link
                  phx-click="delete"
                  phx-value-id={quote.id}
                  data-confirm={"Delete quote #{quote.number}? This cannot be undone."}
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

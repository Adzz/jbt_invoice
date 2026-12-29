defmodule JbtInvoiceWeb.InvoiceLive.Form do
  use JbtInvoiceWeb, :live_view

  alias JbtInvoice.Billing
  alias JbtInvoiceWeb.Format

  @impl true
  def mount(params, _session, socket) do
    {:ok, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :new, _params) do
    invoice = Billing.new_invoice()
    # Start with one empty line item ready to fill in.
    changeset = Billing.change_invoice(invoice, %{"line_items" => %{"0" => %{}}})

    socket
    |> assign(:page_title, "New invoice")
    |> assign(:invoice, invoice)
    |> assign_form(changeset)
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    invoice = Billing.get_invoice!(id)

    socket
    |> assign(:page_title, "Invoice #{invoice.number}")
    |> assign(:invoice, invoice)
    |> assign_form(Billing.change_invoice(invoice))
  end

  @impl true
  def handle_event("validate", %{"invoice" => params}, socket) do
    changeset = Billing.change_invoice(socket.assigns.invoice, params)
    {:noreply, assign_form(socket, Map.put(changeset, :action, :validate))}
  end

  def handle_event("save", %{"invoice" => params}, socket) do
    result =
      case socket.assigns.live_action do
        :new -> Billing.create_invoice(params)
        :edit -> Billing.update_invoice(socket.assigns.invoice, params)
      end

    case result do
      {:ok, invoice} ->
        {:noreply,
         socket
         |> put_flash(:info, "Invoice #{invoice.number} saved")
         |> redirect(to: ~p"/invoices/#{invoice}")}

      {:error, _changeset} ->
        # Show the errors against the form as it was typed, rows and all.
        changeset = Billing.change_invoice(socket.assigns.invoice, params)
        {:noreply, assign_form(socket, Map.put(changeset, :action, :validate))}
    end
  end

  defp assign_form(socket, changeset) do
    socket
    |> assign(:form, to_form(changeset))
    |> assign(:totals, Billing.totals(changeset))
    |> assign(:vat_enabled, Ecto.Changeset.get_field(changeset, :vat_enabled))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="font-display text-4xl">{@page_title}</h1>

      <.form for={@form} id="invoice-form" phx-change="validate" phx-submit="save" class="mt-6">
        <div class="grid gap-x-4 sm:grid-cols-2">
          <.input field={@form[:number]} label="Invoice number" autocomplete="off" />
          <.input field={@form[:issued_on]} type="date" label="Date" />
        </div>
        <.input
          field={@form[:client]}
          label="Invoice for"
          placeholder="Client name"
          autocomplete="off"
        />
        <.input
          field={@form[:address]}
          type="textarea"
          label="Client address"
          rows="3"
          placeholder="One part per line"
        />

        <h2 class="mt-8 font-display text-3xl">Line items</h2>

        <div id="line-items" class="mt-2">
          <.inputs_for :let={item} field={@form[:line_items]}>
            <div class="grid grid-cols-[minmax(0,1fr)_7.5rem_2.75rem] gap-x-3 border-t border-base-300 pt-3 sm:grid-cols-[minmax(0,1fr)_10rem_7.5rem_2.75rem]">
              <input type="hidden" name="invoice[line_items_sort][]" value={item.index} />
              <div class="col-span-3 sm:col-span-1">
                <.input
                  field={item[:description]}
                  type="textarea"
                  rows="2"
                  placeholder="Description of work"
                  aria-label={"Description, item #{item.index + 1}"}
                />
              </div>
              <.input
                field={item[:work_date]}
                type="date"
                aria-label={"Date of work, item #{item.index + 1}"}
              />
              <.input
                field={item[:price]}
                inputmode="decimal"
                autocomplete="off"
                placeholder="£0.00"
                class="w-full input text-right"
                aria-label={"Price, item #{item.index + 1}"}
              />
              <button
                type="button"
                name="invoice[line_items_drop][]"
                value={item.index}
                phx-click={JS.dispatch("change")}
                class="btn btn-ghost btn-square"
                aria-label={"Remove item #{item.index + 1}"}
              >
                <.icon name="hero-x-mark" class="size-5" />
              </button>
            </div>
          </.inputs_for>
          <input type="hidden" name="invoice[line_items_drop][]" />
        </div>

        <button
          type="button"
          id="add-line-item"
          name="invoice[line_items_sort][]"
          value="new"
          phx-click={JS.dispatch("change")}
          class="btn mt-2"
        >
          Add line item
        </button>

        <div class="mt-6 flex flex-wrap items-center gap-x-3">
          <.input field={@form[:vat_enabled]} type="checkbox" label="Add VAT at" />
          <div class="w-24">
            <.input
              field={@form[:vat_rate]}
              inputmode="decimal"
              autocomplete="off"
              class="w-full input text-right"
              aria-label="VAT rate, percent"
            />
          </div>
          <span class="mb-2">%</span>
        </div>

        <dl id="totals" class="mt-2 grid grid-cols-[1fr_auto] gap-y-1 tabular-nums">
          <dt :if={@vat_enabled}>Subtotal</dt>
          <dd :if={@vat_enabled} id="subtotal" class="text-right">
            {Format.money(@totals.subtotal)}
          </dd>
          <dt :if={@vat_enabled}>VAT</dt>
          <dd :if={@vat_enabled} id="vat" class="text-right">{Format.money(@totals.vat)}</dd>
          <dt class="mt-2 border-t-2 border-primary pt-2 font-display text-3xl">Total</dt>
          <dd
            id="total"
            class="mt-2 border-t-2 border-primary pt-2 pl-6 text-right font-display text-3xl"
          >
            {Format.money(@totals.total)}
          </dd>
        </dl>

        <div class="mt-8 flex gap-3">
          <.button variant="primary" phx-disable-with="Saving...">Save invoice</.button>
          <.button navigate={~p"/"}>Cancel</.button>
        </div>
      </.form>
    </Layouts.app>
    """
  end
end

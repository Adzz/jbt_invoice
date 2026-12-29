defmodule JbtInvoiceWeb.BusinessLive do
  use JbtInvoiceWeb, :live_view

  alias JbtInvoice.Billing

  @impl true
  def mount(_params, _session, socket) do
    details = Billing.get_business_details()

    {:ok,
     socket
     |> assign(:page_title, "Business details")
     |> assign(:details, details)
     |> assign(:form, to_form(Billing.change_business_details(details)))}
  end

  @impl true
  def handle_event("validate", %{"business_details" => params}, socket) do
    changeset = Billing.change_business_details(socket.assigns.details, params)
    {:noreply, assign(socket, :form, to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"business_details" => params}, socket) do
    case Billing.update_business_details(socket.assigns.details, params) do
      {:ok, details} ->
        {:noreply,
         socket
         |> put_flash(:info, "Business details saved")
         |> assign(:details, details)
         |> assign(:form, to_form(Billing.change_business_details(details)))}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="font-display text-4xl">Business details</h1>
      <p class="mt-2 text-base-content/70">
        These are printed on every invoice and quote, including ones you have already made.
      </p>

      <.form for={@form} id="business-form" phx-change="validate" phx-submit="save" class="mt-6">
        <.input field={@form[:company]} label="Company name" />
        <.input field={@form[:signoff]} label="Sign-off line" />
        <.input field={@form[:address_line1]} label="Address line 1" />
        <.input field={@form[:address_line2]} label="Address line 2" />
        <.input field={@form[:phone]} label="Phone" />
        <.input field={@form[:email]} label="Email" />
        <.input field={@form[:website]} label="Website" />
        <.input field={@form[:account_name]} label="Bank account name" />
        <.input field={@form[:account_number]} label="Bank account number" />
        <.input field={@form[:sort_code]} label="Sort code" />
        <.input field={@form[:vat_number]} label="VAT registration number" />

        <h2 class="mt-8 font-display text-3xl">Standard quote terms</h2>
        <p class="mt-1 mb-3 text-sm text-base-content/70">
          Each new quote starts with a copy of these, which you can change for that quote.
          Changing them here does not change quotes you have already made. Each line prints as
          its own paragraph, an empty line leaves a bigger gap, and lines starting with a dash
          print as a list.
        </p>
        <.input
          field={@form[:quote_terms]}
          type="textarea"
          rows="14"
          aria-label="Standard quote terms"
        />

        <div class="mt-6">
          <.button variant="primary" phx-disable-with="Saving...">Save details</.button>
        </div>
      </.form>
    </Layouts.app>
    """
  end
end

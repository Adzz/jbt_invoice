defmodule JbtInvoiceWeb.QuoteLive.Form do
  use JbtInvoiceWeb, :live_view

  alias JbtInvoice.Quotes
  alias JbtInvoice.Quotes.QuoteItem
  alias JbtInvoiceWeb.Format

  @impl true
  def mount(params, _session, socket) do
    {:ok, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :new, _params) do
    quote = Quotes.new_quote()
    # Start with one empty section and its totals, ready to fill in.
    rows = %{"0" => %{"kind" => "section"}, "1" => %{"kind" => "totals"}}

    socket
    |> assign(:page_title, "New quote")
    |> assign(:quote, quote)
    |> assign_form(Quotes.change_quote(quote, %{"items" => rows}))
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    quote = Quotes.get_quote!(id)

    socket
    |> assign(:page_title, "Quote #{quote.number}")
    |> assign(:quote, quote)
    |> assign_form(Quotes.change_quote(quote))
  end

  @impl true
  def handle_event("validate", %{"quote" => params}, socket) do
    changeset = Quotes.change_quote(socket.assigns.quote, arrange(params))
    {:noreply, assign_form(socket, Map.put(changeset, :action, :validate))}
  end

  def handle_event("save", %{"quote" => params}, socket) do
    params = arrange(params)

    result =
      case socket.assigns.live_action do
        :new -> Quotes.create_quote(params)
        :edit -> Quotes.update_quote(socket.assigns.quote, params)
      end

    case result do
      {:ok, quote} ->
        {:noreply, redirect(socket, to: ~p"/quotes/#{quote}")}

      {:error, _changeset} ->
        # Show the errors against the form as it was typed, rows and all.
        changeset = Quotes.change_quote(socket.assigns.quote, params)
        {:noreply, assign_form(socket, Map.put(changeset, :action, :validate))}
    end
  end

  # The "Add ..." and move buttons send their request along with the rest of
  # the form. Apply it to the rows here, so nothing typed so far is lost.
  defp arrange(params) do
    items = params["items"] || %{}
    order = params["items_sort"] || Enum.sort_by(Map.keys(items), &String.to_integer/1)

    {items, order} =
      if params["add"] in QuoteItem.kinds() do
        index =
          [-1 | Enum.map(Map.keys(items), &String.to_integer/1)]
          |> Enum.max()
          |> Kernel.+(1)
          |> Integer.to_string()

        {Map.put(items, index, %{"kind" => params["add"]}), order ++ [index]}
      else
        {items, order}
      end

    order =
      case String.split(params["move"] || "", ":") do
        [index, "up"] -> move(order, index, -1)
        [index, "down"] -> move(order, index, 1)
        _ -> order
      end

    params =
      if params["reset_terms"],
        do:
          Map.merge(params, %{"terms" => Quotes.standard_terms() || "", "terms_enabled" => "true"}),
        else: params

    params
    |> Map.drop(["add", "move", "reset_terms"])
    |> Map.merge(%{"items" => items, "items_sort" => order})
  end

  defp move(order, index, by) do
    from = Enum.find_index(order, &(&1 == index))
    to = from && from + by

    if from && to >= 0 && to < length(order),
      do: order |> List.delete_at(from) |> List.insert_at(to, index),
      else: order
  end

  defp assign_form(socket, changeset) do
    parts = Quotes.parts(changeset)

    socket
    |> assign(:form, to_form(changeset))
    |> assign(:row_totals, row_totals(changeset, parts))
    |> assign(:grand_total, Quotes.grand_total(parts))
    |> assign(:vat_enabled, Ecto.Changeset.get_field(changeset, :vat_enabled))
  end

  # The totals to show beside each totals row, keyed by the row's place in the form.
  defp row_totals(changeset, parts) do
    totals = for part <- parts, part.totals, do: part.totals

    changeset
    |> Ecto.Changeset.apply_changes()
    |> Map.fetch!(:items)
    |> Enum.with_index()
    |> Enum.filter(fn {item, _index} -> item.kind == "totals" end)
    |> Enum.zip(totals)
    |> Map.new(fn {{_item, index}, totals} -> {index, totals} end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="font-display text-4xl">{@page_title}</h1>

      <.form for={@form} id="quote-form" phx-change="validate" phx-submit="save" class="mt-6">
        <div class="grid gap-x-4 sm:grid-cols-2">
          <.input field={@form[:number]} label="Quote number" autocomplete="off" />
          <.input field={@form[:issued_on]} type="date" label="Date" />
        </div>
        <.input
          field={@form[:client]}
          label="Quote for"
          placeholder="Client name or the address of the job"
          autocomplete="off"
        />

        <h2 class="mt-8 font-display text-3xl">What the quote covers</h2>
        <p class="mt-1 text-sm text-base-content/70">
          Add a section for each piece of work. Each line you type prints as its own paragraph,
          and an empty line leaves a bigger gap. A totals row prices the sections above it and
          ends the page, so a quote can hold more than one estimate.
        </p>

        <div id="quote-items" class="mt-3">
          <.inputs_for :let={item} field={@form[:items]}>
            <% kind = item[:kind].value || "section" %>
            <div
              id={"quote-item-#{item.index}"}
              data-kind={kind}
              class={[
                "mb-3 rounded-lg border p-3 transition-colors",
                kind == "section" && "border-base-300 bg-base-100",
                kind == "totals" && "border-primary/40 bg-primary/5",
                kind == "page_break" && "border-dashed border-base-300"
              ]}
            >
              <input type="hidden" name="quote[items_sort][]" value={item.index} />
              <input type="hidden" name={item[:kind].name} value={kind} />

              <div class="flex items-start gap-3">
                <div class="min-w-0 grow">
                  <%= case kind do %>
                    <% "totals" -> %>
                      <div class="flex flex-wrap items-center gap-x-4">
                        <div class="grow">
                          <p class="font-semibold">Totals</p>
                          <p class="text-sm text-base-content/70">
                            Prices the sections above and ends the page.
                          </p>
                        </div>
                        <div class="w-56">
                          <.input
                            field={item[:price]}
                            inputmode="decimal"
                            autocomplete="off"
                            placeholder="Or one price for all of it"
                            class="w-full input text-right"
                            aria-label={"Price for everything above, row #{item.index + 1}"}
                          />
                        </div>
                      </div>
                      <p
                        :if={totals = @row_totals[item.index]}
                        id={"quote-item-#{item.index}-totals"}
                        class="text-sm tabular-nums"
                      >
                        <span :if={@vat_enabled}>
                          Subtotal {Format.money(totals.subtotal)} · VAT {Format.money(totals.vat)} ·
                        </span>
                        <span class="font-semibold">Total {Format.money(totals.total)}</span>
                      </p>
                    <% "page_break" -> %>
                      <p class="font-semibold">New page</p>
                      <p class="text-sm text-base-content/70">
                        Ends the page without totals. Useful for notes and exclusions.
                      </p>
                    <% _section -> %>
                      <div class="grid gap-x-3 sm:grid-cols-[minmax(0,1fr)_9rem]">
                        <.input
                          field={item[:heading]}
                          autocomplete="off"
                          placeholder="Heading in bold, such as “Roof.” (optional)"
                          aria-label={"Heading, row #{item.index + 1}"}
                        />
                        <.input
                          field={item[:price]}
                          inputmode="decimal"
                          autocomplete="off"
                          placeholder="Price (optional)"
                          class="w-full input text-right"
                          aria-label={"Price, row #{item.index + 1}"}
                        />
                      </div>
                      <.input
                        field={item[:body]}
                        type="textarea"
                        rows="5"
                        placeholder="Description of the work"
                        aria-label={"Description, row #{item.index + 1}"}
                      />
                  <% end %>
                </div>

                <div class="flex flex-col">
                  <button
                    type="button"
                    name="quote[move]"
                    value={"#{item.index}:up"}
                    phx-click={JS.dispatch("change")}
                    class="btn btn-ghost btn-square btn-sm"
                    aria-label={"Move row #{item.index + 1} up"}
                  >
                    <.icon name="hero-chevron-up" class="size-4" />
                  </button>
                  <button
                    type="button"
                    name="quote[move]"
                    value={"#{item.index}:down"}
                    phx-click={JS.dispatch("change")}
                    class="btn btn-ghost btn-square btn-sm"
                    aria-label={"Move row #{item.index + 1} down"}
                  >
                    <.icon name="hero-chevron-down" class="size-4" />
                  </button>
                  <button
                    type="button"
                    name="quote[items_drop][]"
                    value={item.index}
                    phx-click={JS.dispatch("change")}
                    class="btn btn-ghost btn-square btn-sm"
                    aria-label={"Remove row #{item.index + 1}"}
                  >
                    <.icon name="hero-x-mark" class="size-4" />
                  </button>
                </div>
              </div>
            </div>
          </.inputs_for>
          <input type="hidden" name="quote[items_drop][]" />
        </div>

        <div class="flex flex-wrap gap-2">
          <button
            :for={
              {kind, label} <- [
                {"section", "Add section"},
                {"totals", "Add totals"},
                {"page_break", "Add new page"}
              ]
            }
            type="button"
            id={"add-#{kind}"}
            name="quote[add]"
            value={kind}
            phx-click={JS.dispatch("change")}
            class="btn"
          >
            {label}
          </button>
        </div>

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

        <dl class="mt-2 grid grid-cols-[1fr_auto] tabular-nums">
          <dt class="border-t-2 border-primary pt-2 font-display text-3xl">Quote total</dt>
          <dd
            id="grand-total"
            class="border-t-2 border-primary pt-2 pl-6 text-right font-display text-3xl"
          >
            {Format.money(@grand_total)}
          </dd>
        </dl>

        <h2 class="mt-10 font-display text-3xl">Terms</h2>
        <p class="mt-1 mb-3 text-sm text-base-content/70">
          Printed on a page of their own at the end of the quote. They start as a copy of your
          standard terms, and changes here are for this quote only. Each line prints as its own
          paragraph, and lines starting with a dash print as a list.
        </p>
        <.input field={@form[:terms_enabled]} type="checkbox" label="End the quote with a terms page" />
        <.input
          field={@form[:terms]}
          type="textarea"
          rows="12"
          placeholder="Terms for this quote"
          aria-label="Terms for this quote"
        />
        <button
          type="button"
          id="reset-terms"
          name="quote[reset_terms]"
          value="true"
          phx-click={JS.dispatch("change")}
          data-confirm="Replace the terms on this quote with your standard terms?"
          class="btn btn-sm"
        >
          Use the standard terms
        </button>
        <.link navigate={~p"/business"} class="link ml-3 text-sm">Edit the standard terms</.link>

        <div class="mt-8 flex gap-3">
          <.button variant="primary" phx-disable-with="Saving...">Save quote</.button>
          <.button navigate={~p"/quotes"}>Cancel</.button>
        </div>
      </.form>
    </Layouts.app>
    """
  end
end

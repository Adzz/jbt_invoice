defmodule JbtInvoice.Billing do
  @moduledoc """
  Invoices, their line items, and the business details printed on them.
  """

  import Ecto.Query

  alias JbtInvoice.Repo
  alias JbtInvoice.Billing.{BusinessDetails, Invoice}

  ## Invoices

  @doc "All invoices, highest number first."
  def list_invoices do
    Invoice
    |> preload(:line_items)
    |> Repo.all()
    |> Enum.sort_by(&{number_value(&1.number), &1.issued_on}, :desc)
  end

  def get_invoice!(id), do: Invoice |> preload(:line_items) |> Repo.get!(id)

  @doc "A blank invoice with the next number and today's date."
  def new_invoice do
    %Invoice{
      number: next_number(),
      issued_on: NaiveDateTime.to_date(NaiveDateTime.local_now()),
      line_items: []
    }
  end

  def change_invoice(%Invoice{} = invoice, attrs \\ %{}), do: Invoice.changeset(invoice, attrs)

  def create_invoice(attrs),
    do: %Invoice{} |> Invoice.changeset(settle_line_items(attrs)) |> Repo.insert()

  def update_invoice(%Invoice{} = invoice, attrs),
    do: invoice |> Invoice.changeset(settle_line_items(attrs)) |> Repo.update()

  def delete_invoice(%Invoice{} = invoice), do: Repo.delete(invoice)

  @doc """
  One more than the highest invoice number in use.

  Keeps any prefix and leading zeros, so "INV-009" is followed by "INV-010".
  """
  def next_number do
    Invoice |> select([i], i.number) |> Repo.all() |> next_number()
  end

  def next_number(numbers) do
    numbers
    |> Enum.flat_map(fn number ->
      case Regex.run(~r/^(.*?)(\d{1,15})$/s, String.trim(number)) do
        [_, prefix, digits] -> [{String.to_integer(digits), prefix, String.length(digits)}]
        nil -> []
      end
    end)
    |> Enum.max_by(&elem(&1, 0), fn -> nil end)
    |> case do
      nil ->
        "1"

      {value, prefix, width} ->
        prefix <> String.pad_leading(Integer.to_string(value + 1), width, "0")
    end
  end

  @doc "The number at the end of an invoice or quote number, for sorting. -1 when there is none."
  def number_value(number) do
    case Regex.run(~r/(\d{1,15})$/, String.trim(number || "")) do
      [_, digits] -> String.to_integer(digits)
      nil -> -1
    end
  end

  @doc """
  The subtotal, VAT and total of an invoice or of a changeset for one.

  VAT is rounded to the nearest penny, with half a penny rounding up.
  """
  def totals(%Ecto.Changeset{} = changeset),
    do: changeset |> Ecto.Changeset.apply_changes() |> totals()

  def totals(%Invoice{} = invoice) do
    subtotal =
      invoice.line_items
      |> Enum.map(&(&1.price || Decimal.new(0)))
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
      |> Decimal.round(2)

    rate = if invoice.vat_enabled, do: invoice.vat_rate || Decimal.new(0), else: Decimal.new(0)
    vat = subtotal |> Decimal.mult(rate) |> Decimal.div(100) |> Decimal.round(2, :half_up)

    %{subtotal: subtotal, vat: vat, total: Decimal.add(subtotal, vat)}
  end

  # The form sends line items keyed by index, with separate lists saying what
  # order they are in and which were removed. Before saving, turn that into a
  # plain ordered list and leave out rows that were never filled in.
  defp settle_line_items(%{"line_items" => items} = attrs) when is_map(items) do
    order = attrs["line_items_sort"] || Enum.sort_by(Map.keys(items), &String.to_integer/1)
    dropped = attrs["line_items_drop"] || []

    kept =
      for index <- order,
          index not in dropped,
          item = items[index],
          not blank_item?(item),
          do: item

    attrs |> Map.drop(["line_items_sort", "line_items_drop"]) |> Map.put("line_items", kept)
  end

  defp settle_line_items(attrs), do: attrs

  defp blank_item?(item) do
    Enum.all?(~w(description work_date price), &(String.trim(to_string(item[&1])) == ""))
  end

  ## Business details

  @doc "The business details row, created empty the first time it is asked for."
  def get_business_details do
    Repo.one(from d in BusinessDetails, order_by: d.id, limit: 1) ||
      Repo.insert!(%BusinessDetails{})
  end

  def change_business_details(%BusinessDetails{} = details, attrs \\ %{}),
    do: BusinessDetails.changeset(details, attrs)

  def update_business_details(%BusinessDetails{} = details, attrs),
    do: details |> BusinessDetails.changeset(attrs) |> Repo.update()
end

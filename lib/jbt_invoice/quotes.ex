defmodule JbtInvoice.Quotes do
  @moduledoc """
  Quotes and the rows that make them up.

  A quote is a list of rows in order. Sections describe the work. A totals row
  prices the sections above it and ends the page, so one quote can hold several
  separately totalled estimates. See `parts/1`.
  """

  import Ecto.Query

  alias JbtInvoice.{Billing, Repo}
  alias JbtInvoice.Quotes.Quote

  @doc "All quotes, highest number first."
  def list_quotes do
    Quote
    |> preload(:items)
    |> Repo.all()
    |> Enum.sort_by(&{Billing.number_value(&1.number), &1.issued_on}, :desc)
  end

  def get_quote!(id), do: Quote |> preload(:items) |> Repo.get!(id)

  @doc "A blank quote with the next number, today's date and a copy of the standard terms."
  def new_quote do
    terms = standard_terms()

    %Quote{
      number: next_number(),
      issued_on: NaiveDateTime.to_date(NaiveDateTime.local_now()),
      items: [],
      terms: terms,
      terms_enabled: terms != nil
    }
  end

  @doc "The standard terms from the business details, or nil when none have been written."
  def standard_terms do
    case String.trim(Billing.get_business_details().quote_terms || "") do
      "" -> nil
      terms -> terms
    end
  end

  @doc "The terms to print on the quote's last page, or nil when it has none."
  def printed_terms(%Quote{terms_enabled: true, terms: terms}) when is_binary(terms) do
    if String.trim(terms) == "", do: nil, else: terms
  end

  def printed_terms(%Quote{}), do: nil

  def change_quote(%Quote{} = quote, attrs \\ %{}), do: Quote.changeset(quote, attrs)

  def create_quote(attrs),
    do: %Quote{} |> Quote.changeset(settle_items(attrs)) |> Repo.insert()

  def update_quote(%Quote{} = quote, attrs),
    do: quote |> Quote.changeset(settle_items(attrs)) |> Repo.update()

  def delete_quote(%Quote{} = quote), do: Repo.delete(quote)

  @doc "One more than the highest quote number in use."
  def next_number do
    Quote |> select([q], q.number) |> Repo.all() |> Billing.next_number()
  end

  @doc """
  The quote split into parts, each of which starts on a new page.

  A part is the sections up to the next totals row or page break. Its `:totals`
  are `nil` when it ended without a totals row. The subtotal is the price typed
  on the totals row or, when that is blank, the sum of the section prices.
  VAT is rounded to the nearest penny, with half a penny rounding up.
  """
  def parts(%Ecto.Changeset{} = changeset),
    do: changeset |> Ecto.Changeset.apply_changes() |> parts()

  def parts(%Quote{} = quote) do
    {parts, sections} =
      Enum.reduce(quote.items, {[], []}, fn item, {parts, sections} ->
        case item.kind do
          "totals" -> {[part(quote, sections, item) | parts], []}
          "page_break" -> {[part(quote, sections, nil) | parts], []}
          _section -> {parts, [item | sections]}
        end
      end)

    parts =
      if sections != [] or parts == [], do: [part(quote, sections, nil) | parts], else: parts

    Enum.reverse(parts)
  end

  defp part(_quote, sections, nil), do: %{sections: Enum.reverse(sections), totals: nil}

  defp part(quote, sections, totals_row) do
    subtotal =
      (totals_row.price || sections |> Enum.map(&(&1.price || Decimal.new(0))) |> sum())
      |> Decimal.round(2)

    rate = if quote.vat_enabled, do: quote.vat_rate || Decimal.new(0), else: Decimal.new(0)
    vat = subtotal |> Decimal.mult(rate) |> Decimal.div(100) |> Decimal.round(2, :half_up)

    %{
      sections: Enum.reverse(sections),
      totals: %{subtotal: subtotal, vat: vat, total: Decimal.add(subtotal, vat)}
    }
  end

  @doc "The sum of every part's total: what the whole quote comes to."
  def grand_total(parts) do
    parts |> Enum.flat_map(&if(&1.totals, do: [&1.totals.total], else: [])) |> sum()
  end

  defp sum(amounts), do: Enum.reduce(amounts, Decimal.new(0), &Decimal.add/2)

  # The form sends rows keyed by index, with separate lists saying what order
  # they are in and which were removed. Before saving, turn that into a plain
  # ordered list and leave out sections that were never filled in.
  defp settle_items(%{"items" => items} = attrs) when is_map(items) do
    order = attrs["items_sort"] || Enum.sort_by(Map.keys(items), &String.to_integer/1)
    dropped = attrs["items_drop"] || []

    kept =
      for index <- order,
          index not in dropped,
          item = items[index],
          not blank_section?(item),
          do: item

    attrs |> Map.drop(["items_sort", "items_drop"]) |> Map.put("items", kept)
  end

  defp settle_items(attrs), do: attrs

  defp blank_section?(item) do
    item["kind"] in [nil, "", "section"] and
      Enum.all?(~w(heading body price), &(String.trim(to_string(item[&1])) == ""))
  end
end

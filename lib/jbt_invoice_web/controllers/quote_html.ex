defmodule JbtInvoiceWeb.QuoteHTML do
  @moduledoc """
  The printable quote.

  Laid out in points on an A4 sheet like the invoice, matching the original
  InDesign quote design. Each part of the quote starts on a new page.
  """
  use JbtInvoiceWeb, :html

  import JbtInvoiceWeb.InvoiceHTML, only: [line: 1]

  alias JbtInvoiceWeb.Format

  embed_templates "quote_html/*"

  # The middle of the price column, in points from the left of the page.
  @price_centre 525.8

  @doc "A line of text centred on the price column."
  attr :y, :float, required: true
  attr :size, :float, required: true
  attr :font, :atom, default: :display
  attr :class, :string, default: nil
  slot :inner_block, required: true

  def price_line(assigns) do
    assigns =
      assigns
      |> assign(:left, @price_centre - 60)
      |> assign(:class, String.trim("q-price-line #{assigns.class}"))

    ~H"""
    <.line y={@y} left={@left} size={@size} font={@font} class={@class}>
      {render_slot(@inner_block)}
    </.line>
    """
  end

  @doc "A label in the sidebar with the lines of text under it."
  attr :label, :string, required: true
  attr :lines, :list, required: true
  attr :y, :float, required: true
  attr :step, :float, default: 13.0

  def side_block(assigns) do
    ~H"""
    <.line y={@y} left={34.0} size={12.0} font={:body} class="inv-light">{@label}</.line>
    <.line
      :for={{text, index} <- Enum.with_index(@lines)}
      y={@y + 16.0 + index * @step}
      left={34.0}
      size={11.0}
      font={:body}
      class="inv-bold"
    >
      {text}
    </.line>
    """
  end

  @doc "The business address as one line per part: the company, then each comma-separated piece."
  def address_lines(business) do
    pieces =
      [business.address_line1, business.address_line2]
      |> Enum.flat_map(&String.split(&1 || "", ","))

    present([business.company | pieces])
  end

  def contact_lines(business) do
    website = String.replace_prefix(business.website || "", "www.", "")
    present([business.phone, business.email, website])
  end

  defp present(lines) do
    lines |> Enum.map(&String.trim(&1 || "")) |> Enum.reject(&(&1 == ""))
  end

  @doc """
  The paragraphs a part prints, in order.

  Each line of a section's description is a paragraph. The heading runs into the
  first one in bold, and the price sits beside the last. `:gap` marks a
  paragraph that starts a section or follows an empty line, which gets more
  space above it.
  """
  def paragraphs(part) do
    Enum.flat_map(part.sections, fn section ->
      lines =
        (section.body || "")
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.drop_while(&(&1 == ""))

      {paragraphs, _gap} =
        Enum.reduce(lines, {[], true}, fn
          "", {paragraphs, _gap} -> {paragraphs, true}
          text, {paragraphs, gap} -> {[%{text: text, gap: gap} | paragraphs], false}
        end)

      heading = String.trim(section.heading || "")

      paragraphs =
        case Enum.reverse(paragraphs) do
          [] when heading == "" and is_nil(section.price) -> []
          [] -> [%{text: "", gap: true}]
          paragraphs -> paragraphs
        end

      last = length(paragraphs) - 1

      paragraphs
      |> Enum.with_index()
      |> Enum.map(fn {paragraph, index} ->
        paragraph
        |> Map.put(:heading, if(index == 0 and heading != "", do: heading))
        |> Map.put(:price, if(index == last, do: section.price))
      end)
    end)
  end

  @doc """
  The paragraphs of the terms page.

  Each line is a paragraph, and one after an empty line gets a `:gap` above it.
  A line starting with a dash is a `:bullet`, printed as a list item.
  """
  def terms_paragraphs(terms) do
    {paragraphs, _gap} =
      terms
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.drop_while(&(&1 == ""))
      |> Enum.reduce({[], false}, fn
        "", {paragraphs, _gap} ->
          {paragraphs, true}

        text, {paragraphs, gap} ->
          paragraph =
            case Regex.run(~r/^[-–—•]\s*(.+)$/u, text) do
              [_, item] -> %{text: item, gap: gap, bullet: true}
              nil -> %{text: text, gap: gap, bullet: false}
            end

          {[paragraph | paragraphs], false}
      end)

    Enum.reverse(paragraphs)
  end

  @doc "The sheets to print: one for each part of the quote, then the terms if there are any."
  def sheets(parts, nil), do: Enum.map(parts, &{:part, &1})
  def sheets(parts, terms), do: sheets(parts, nil) ++ [{:terms, terms_paragraphs(terms)}]

  @doc "Whether any amount on the quote has pence. If none does, amounts print as whole pounds."
  def pence?(quote, parts) do
    totals = for part <- parts, part.totals, amount <- Map.values(part.totals), do: amount
    prices = for item <- quote.items, item.price, do: item.price

    Enum.any?(totals ++ prices, &(not Decimal.equal?(&1, Decimal.round(&1, 0))))
  end

  def money(amount, pence), do: Format.money(amount, pence: pence)
end

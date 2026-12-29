defmodule JbtInvoiceWeb.InvoiceHTML do
  @moduledoc """
  The printable invoice.

  The page is laid out in points on an A4 sheet (595 x 842), matching the
  original InDesign design. Text is placed by its baseline.
  """
  use JbtInvoiceWeb, :html

  alias JbtInvoiceWeb.Format

  embed_templates "invoice_html/*"

  # How far below the top of a line of text its baseline sits, as a share of the font size.
  @baseline %{display: 0.8675, body: 0.888}

  @doc "One line of text placed by its baseline."
  attr :y, :float, required: true, doc: "baseline, in points from the top of the page"
  attr :size, :float, required: true
  attr :font, :atom, default: :display, values: [:display, :body]
  attr :left, :float, default: nil
  attr :right, :float, default: nil, doc: "distance of the right edge from the left of the page"
  attr :class, :string, default: nil
  attr :rest, :global
  slot :inner_block, required: true

  def line(assigns) do
    top = assigns.y - assigns.size * @baseline[assigns.font]

    side =
      if assigns.right,
        do: "right:#{Float.round(595.276 - assigns.right, 2)}pt",
        else: "left:#{assigns.left}pt"

    assigns =
      assign(assigns, :style, "top:#{Float.round(top, 2)}pt;#{side};font-size:#{assigns.size}pt")

    ~H"""
    <div class={["inv-line", "inv-#{@font}", @class]} style={@style} {@rest}>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc "A label and its value in the dark sidebar."
  attr :label, :string, required: true
  attr :value, :string, default: nil
  attr :y, :float, required: true

  def side_field(assigns) do
    ~H"""
    <.line y={@y} left={32.7} size={11.7} font={:body}>{@label}</.line>
    <.line
      :if={@value not in [nil, ""]}
      y={@y + 16.3}
      left={32.7}
      size={11.0}
      font={:body}
      class="inv-bold"
    >
      {@value}
    </.line>
    """
  end

  @doc "The client's address as lines, with the size to print them at so they fit above the table."
  def address_lines(address) do
    lines =
      (address || "")
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    size = if length(lines) > 4, do: max(6.0, 14.5 * 4 / length(lines)), else: 14.5
    {lines, Float.round(size, 2)}
  end

  @doc "Whether any amount on the invoice has pence. If none does, amounts print as whole pounds."
  def pence?(invoice, totals) do
    [totals.vat | Enum.map(invoice.line_items, &(&1.price || Decimal.new(0)))]
    |> Enum.any?(&(not Decimal.equal?(&1, Decimal.round(&1, 0))))
  end

  def printed_items(invoice) do
    Enum.reject(invoice.line_items, fn item ->
      String.trim(item.description || "") == "" and is_nil(item.price) and is_nil(item.work_date)
    end)
  end
end

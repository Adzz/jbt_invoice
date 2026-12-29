defmodule JbtInvoiceWeb.QuoteControllerTest do
  use JbtInvoiceWeb.ConnCase, async: true

  alias JbtInvoice.{Billing, Quotes}

  defp page(conn, items, attrs \\ %{}) do
    {:ok, _} =
      Billing.update_business_details(Billing.get_business_details(), %{
        "company" => "JBT LTD",
        "address_line1" => "94 Napier Road, Southsea",
        "address_line2" => "Portsmouth, PO5 2RB",
        "website" => "www.jbtrenovations.co.uk"
      })

    {:ok, quote} =
      Quotes.create_quote(
        Map.merge(
          %{
            "number" => "97",
            "issued_on" => "2026-12-09",
            "client" => "Smith & Co",
            "items" => items
          },
          attrs
        )
      )

    conn |> get(~p"/quotes/#{quote}") |> html_response(200) |> LazyHTML.from_document()
  end

  defp texts(page, selector) do
    page |> LazyHTML.query(selector) |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  test "the printable page has one sheet per part, with totals where asked for", %{conn: conn} do
    page =
      page(conn, [
        %{
          "kind" => "section",
          "heading" => "Roof.",
          "body" => "Strip tiles\n\nAll scaffolding",
          "price" => "8430"
        },
        %{"kind" => "totals"},
        %{"kind" => "section", "body" => "Not included: staircase"},
        %{"kind" => "page_break"},
        %{"kind" => "section", "heading" => "Extras.", "body" => "Skip hire"},
        %{"kind" => "totals", "price" => "1000"}
      ])

    assert page |> LazyHTML.query(".inv-page") |> Enum.count() == 3
    assert page |> LazyHTML.query("[data-totals]") |> Enum.count() == 2

    html = LazyHTML.to_html(page)
    assert html =~ "Smith &amp; Co"
    assert html =~ "09/12/2026"
    assert html =~ "£10,116"
    assert html =~ "£1,200"
    refute html =~ "£1,200.00"

    # Each line is a paragraph, the heading leads the first, the price sits by the last.
    assert texts(page, ".q-row-text") ==
             [
               "Roof. Strip tiles",
               "All scaffolding",
               "Not included: staircase",
               "Extras. Skip hire"
             ]

    assert texts(page, ".q-row-price") == ["", "£8,430", "", ""]
    assert texts(page, ".q-row-text b") == ["Roof.", "Extras."]
    assert page |> LazyHTML.query(".q-row-gap") |> Enum.count() == 4
  end

  test "the sidebar lists the business address and contact details", %{conn: conn} do
    page = page(conn, [])

    assert texts(page, ".inv-on-dark .inv-bold") ==
             ["97", "09/12/2026", "JBT LTD", "94 Napier Road", "Southsea", "Portsmouth"] ++
               ["PO5 2RB", "jbtrenovations.co.uk"]
  end

  test "pence are printed when any amount has them, and VAT lines only with VAT", %{conn: conn} do
    page =
      page(
        conn,
        [%{"kind" => "section", "body" => "Door", "price" => "99.50"}, %{"kind" => "totals"}],
        %{"vat_enabled" => "false"}
      )

    html = LazyHTML.to_html(page)
    assert texts(page, ".q-row-price") == ["£99.50"]
    refute html =~ "Sub total"
    assert html =~ "TOTAL"
  end
end

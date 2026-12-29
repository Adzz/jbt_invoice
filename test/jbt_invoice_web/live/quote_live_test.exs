defmodule JbtInvoiceWeb.QuoteLiveTest do
  use JbtInvoiceWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias JbtInvoice.Quotes

  defp saved_quote do
    {:ok, quote} =
      Quotes.create_quote(%{
        "number" => "97",
        "issued_on" => "2026-12-09",
        "client" => "8 Woodfield Avenue",
        "items" => [
          %{"kind" => "section", "heading" => "Roof.", "body" => "Strip tiles", "price" => "400"},
          %{"kind" => "totals"}
        ]
      })

    quote
  end

  test "the list shows each quote with its total", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/quotes")
    assert has_element?(view, "#no-quotes")

    quote = saved_quote()
    {:ok, view, _html} = live(conn, ~p"/quotes")
    assert has_element?(view, "#quote-#{quote.id}", "8 Woodfield Avenue")
    assert has_element?(view, "#quote-#{quote.id}", "£480.00")
  end

  test "a quote can be deleted from the list", %{conn: conn} do
    quote = saved_quote()
    {:ok, view, _html} = live(conn, ~p"/quotes")

    view |> element("#quote-#{quote.id} a", "Delete") |> render_click()

    refute has_element?(view, "#quote-#{quote.id}")
    assert Quotes.list_quotes() == []
  end

  test "a new quote takes the next number and totals as you type", %{conn: conn} do
    saved_quote()
    {:ok, view, _html} = live(conn, ~p"/quotes/new")

    assert view |> element("#quote_number") |> render() =~ ~s(value="98")
    assert has_element?(view, "#quote-item-0[data-kind=section]")
    assert has_element?(view, "#quote-item-1[data-kind=totals]")

    view
    |> form("#quote-form", quote: %{items: %{"0" => %{heading: "Roof.", price: "1,250.50"}}})
    |> render_change()

    assert view |> element("#quote-item-1-totals") |> render() =~ "£1,500.60"
    assert view |> element("#grand-total") |> render() =~ "£1,500.60"

    # One price for the lot replaces the section prices.
    view |> form("#quote-form", quote: %{items: %{"1" => %{price: "2000"}}}) |> render_change()
    assert view |> element("#grand-total") |> render() =~ "£2,400.00"

    view |> form("#quote-form", quote: %{vat_enabled: false}) |> render_change()
    assert view |> element("#grand-total") |> render() =~ "£2,000.00"
  end

  test "rows can be added, moved and removed without losing what was typed", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/quotes/new")

    rows = %{
      "0" => %{"kind" => "section", "heading" => "Roof.", "body" => "", "price" => "10"},
      "1" => %{"kind" => "totals", "price" => ""}
    }

    # The "Add ..." buttons send the form along with the kind of row asked for.
    render_change(view, "validate", %{
      "quote" => %{"items" => rows, "items_sort" => ["0", "1"], "add" => "page_break"}
    })

    assert has_element?(view, "#quote-item-2[data-kind=page_break]")
    assert view |> element("#quote_items_0_heading") |> render() =~ "Roof."

    rows = Map.put(rows, "2", %{"kind" => "page_break"})

    # Moving the totals row up puts it above the section.
    render_change(view, "validate", %{
      "quote" => %{"items" => rows, "items_sort" => ["0", "1", "2"], "move" => "1:up"}
    })

    assert has_element?(view, "#quote-item-0[data-kind=totals]")
    assert has_element?(view, "#quote-item-1[data-kind=section]")
    assert view |> element("#quote_items_1_heading") |> render() =~ "Roof."

    render_change(view, "validate", %{
      "quote" => %{"items" => rows, "items_sort" => ["0", "1", "2"], "items_drop" => ["", "2"]}
    })

    refute has_element?(view, "#quote-item-2")
  end

  test "a new quote starts with the standard terms, which can be changed and put back", %{
    conn: conn
  } do
    {:ok, _} =
      JbtInvoice.Billing.update_business_details(JbtInvoice.Billing.get_business_details(), %{
        "quote_terms" => "Valid for 30 days."
      })

    {:ok, view, _html} = live(conn, ~p"/quotes/new")
    assert view |> element("#quote_terms") |> render() =~ "Valid for 30 days."
    assert has_element?(view, "#quote_terms_enabled[checked]")

    view
    |> form("#quote-form",
      quote: %{client: "x", terms: "Valid for 7 days.", terms_enabled: false}
    )
    |> render_change()

    assert view |> element("#quote_terms") |> render() =~ "Valid for 7 days."

    # The "Use the standard terms" button sends the form along with its request.
    render_change(view, "validate", %{
      "quote" => %{"client" => "x", "terms" => "Valid for 7 days.", "reset_terms" => "true"}
    })

    assert view |> element("#quote_terms") |> render() =~ "Valid for 30 days."
    assert has_element?(view, "#quote_terms_enabled[checked]")

    view |> form("#quote-form", quote: %{terms: "Valid for 14 days."}) |> render_submit()
    assert [%{terms: "Valid for 14 days.", terms_enabled: true}] = Quotes.list_quotes()
  end

  test "saving a new quote opens the printable page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/quotes/new")

    view
    |> form("#quote-form",
      quote: %{
        client: "12 Acacia Avenue",
        items: %{"0" => %{heading: "Kitchen.", body: "Fit units\nTile splashback", price: "250"}}
      }
    )
    |> render_submit()

    [quote] = Quotes.list_quotes()
    assert quote.number == "1"
    assert Enum.map(quote.items, & &1.kind) == ["section", "totals"]
    assert_redirect(view, ~p"/quotes/#{quote}")
  end

  test "problems are shown and nothing is saved", %{conn: conn} do
    saved_quote()
    {:ok, view, _html} = live(conn, ~p"/quotes/new")

    html =
      view
      |> form("#quote-form",
        quote: %{number: "97", client: "", items: %{"0" => %{body: "x", price: "12x"}}}
      )
      |> render_submit()

    assert html =~ "is already used by another quote"
    assert html =~ "can&#39;t be blank"
    assert html =~ "is invalid"
    assert length(Quotes.list_quotes()) == 1
  end

  test "a quote can be edited", %{conn: conn} do
    quote = saved_quote()
    {:ok, view, _html} = live(conn, ~p"/quotes/#{quote}/edit")

    assert view |> element("#quote_items_0_body") |> render() =~ "Strip tiles"

    view
    |> form("#quote-form", quote: %{items: %{"0" => %{price: "500"}}})
    |> render_submit()

    assert_redirect(view, ~p"/quotes/#{quote}")
    parts = quote.id |> Quotes.get_quote!() |> Quotes.parts()
    assert Decimal.equal?(Quotes.grand_total(parts), "600")
  end
end

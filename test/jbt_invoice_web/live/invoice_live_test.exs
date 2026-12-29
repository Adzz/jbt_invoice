defmodule JbtInvoiceWeb.InvoiceLiveTest do
  use JbtInvoiceWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias JbtInvoice.Billing

  defp invoice(attrs \\ %{}) do
    {:ok, invoice} =
      Billing.create_invoice(
        Map.merge(
          %{
            "number" => "360",
            "issued_on" => "2026-12-24",
            "client" => "Leapfrog Nursery",
            "line_items" => [%{"description" => "Ceiling repair", "price" => "400"}]
          },
          attrs
        )
      )

    invoice
  end

  test "the list shows each invoice with its total", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    assert has_element?(view, "#no-invoices")

    invoice = invoice()
    {:ok, view, _html} = live(conn, ~p"/")
    assert has_element?(view, "#invoice-#{invoice.id}", "Leapfrog Nursery")
    assert has_element?(view, "#invoice-#{invoice.id}", "£480.00")
  end

  test "an invoice can be deleted from the list", %{conn: conn} do
    invoice = invoice()
    {:ok, view, _html} = live(conn, ~p"/")

    view |> element("#invoice-#{invoice.id} a", "Delete") |> render_click()

    refute has_element?(view, "#invoice-#{invoice.id}")
    assert Billing.list_invoices() == []
  end

  test "a new invoice takes the next number and totals as you type", %{conn: conn} do
    invoice()
    {:ok, view, _html} = live(conn, ~p"/invoices/new")

    assert view |> element("#invoice_number") |> render() =~ ~s(value="361")

    view
    |> form("#invoice-form",
      invoice: %{line_items: %{"0" => %{description: "Roof repair", price: "1,250.50"}}}
    )
    |> render_change()

    assert view |> element("#subtotal") |> render() =~ "£1,250.50"
    assert view |> element("#vat") |> render() =~ "£250.10"
    assert view |> element("#total") |> render() =~ "£1,500.60"

    view |> form("#invoice-form", invoice: %{vat_enabled: false}) |> render_change()
    assert view |> element("#total") |> render() =~ "£1,250.50"
    refute has_element?(view, "#vat")
  end

  test "line items can be added and removed", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/invoices/new")
    assert has_element?(view, "#invoice_line_items_0_description")
    refute has_element?(view, "#invoice_line_items_1_description")

    # The "Add line item" button sends the form with one more row asked for.
    render_change(view, "validate", %{
      "invoice" => %{
        "line_items" => %{"0" => %{"description" => "First", "price" => "10"}},
        "line_items_sort" => ["0", "new"]
      }
    })

    assert has_element?(view, "#invoice_line_items_1_description")

    render_change(view, "validate", %{
      "invoice" => %{
        "line_items" => %{
          "0" => %{"description" => "First", "price" => "10"},
          "1" => %{"description" => "Second", "price" => "5"}
        },
        "line_items_sort" => ["0", "1"],
        "line_items_drop" => ["", "0"]
      }
    })

    refute has_element?(view, "#invoice_line_items_1_description")
    assert view |> element("#invoice_line_items_0_description") |> render() =~ "Second"
    assert view |> element("#total") |> render() =~ "£6.00"
  end

  test "saving a new invoice opens the printable page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/invoices/new")

    view
    |> form("#invoice-form",
      invoice: %{
        client: "Acme Lettings",
        line_items: %{"0" => %{description: "Fit new door", price: "250"}}
      }
    )
    |> render_submit()

    [invoice] = Billing.list_invoices()
    assert invoice.number == "1"
    assert invoice.client == "Acme Lettings"
    assert_redirect(view, ~p"/invoices/#{invoice}")
  end

  test "problems are shown and nothing is saved", %{conn: conn} do
    invoice()
    {:ok, view, _html} = live(conn, ~p"/invoices/new")

    html =
      view
      |> form("#invoice-form",
        invoice: %{
          number: "360",
          client: "",
          line_items: %{"0" => %{description: "x", price: "12x"}}
        }
      )
      |> render_submit()

    assert html =~ "is already used by another invoice"
    assert html =~ "can&#39;t be blank"
    assert html =~ "is invalid"
    assert length(Billing.list_invoices()) == 1
  end

  test "an invoice can be edited", %{conn: conn} do
    invoice = invoice()
    {:ok, view, _html} = live(conn, ~p"/invoices/#{invoice}/edit")

    assert view |> element("#invoice_line_items_0_description") |> render() =~ "Ceiling repair"

    view |> form("#invoice-form", invoice: %{client: "Leapfrog Nursery Ltd"}) |> render_submit()

    assert_redirect(view, ~p"/invoices/#{invoice}")
    assert Billing.get_invoice!(invoice.id).client == "Leapfrog Nursery Ltd"
    assert length(Billing.get_invoice!(invoice.id).line_items) == 1
  end

  test "business details can be changed", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/business")

    view
    |> form("#business-form", business_details: %{vat_number: "GB 123 4567 89"})
    |> render_submit()

    assert Billing.get_business_details().vat_number == "GB 123 4567 89"
  end
end

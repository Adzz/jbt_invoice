defmodule JbtInvoiceWeb.InvoiceControllerTest do
  use JbtInvoiceWeb.ConnCase, async: true

  alias JbtInvoice.Billing

  test "the printable page shows the invoice and the business details", %{conn: conn} do
    {:ok, _} =
      Billing.update_business_details(Billing.get_business_details(), %{
        "company" => "JBT LTD",
        "sort_code" => "60-83-71",
        "vat_number" => "GB 123 4567 89"
      })

    {:ok, invoice} =
      Billing.create_invoice(%{
        "number" => "361",
        "issued_on" => "2026-12-29",
        "client" => "Acme & Sons <Lettings>",
        "address" => "1 High Street\nPortsmouth",
        "line_items" => [
          %{"description" => "Fit new door", "price" => "1250.50", "work_date" => "2026-12-28"},
          %{"description" => "Paint hallway", "price" => "99.99"}
        ]
      })

    html = conn |> get(~p"/invoices/#{invoice}") |> html_response(200)

    assert html =~ "Acme &amp; Sons &lt;Lettings&gt;"
    assert html =~ "29/12/2026"
    assert html =~ "28/12/2026"
    assert html =~ "1 High Street"
    assert html =~ "Fit new door"
    assert html =~ "£1,250.50"
    assert html =~ "£1,350.49"
    assert html =~ "£270.10"
    assert html =~ "£1,620.59"
    assert html =~ "60-83-71"
    assert html =~ "GB 123 4567 89"
  end

  test "whole-pound invoices print without pence, and VAT can be left off", %{conn: conn} do
    {:ok, invoice} =
      Billing.create_invoice(%{
        "number" => "1",
        "issued_on" => "2026-12-29",
        "client" => "Acme",
        "vat_enabled" => "false",
        "line_items" => [%{"description" => "Labour", "price" => "400"}]
      })

    html = conn |> get(~p"/invoices/#{invoice}") |> html_response(200)

    assert html =~ "£400"
    refute html =~ "£400.00"
    refute html =~ "Sub total"
  end
end

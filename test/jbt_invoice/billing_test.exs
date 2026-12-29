defmodule JbtInvoice.BillingTest do
  use JbtInvoice.DataCase, async: true

  alias JbtInvoice.Billing
  alias JbtInvoice.Billing.Invoice

  @valid %{
    "number" => "361",
    "issued_on" => "2026-12-29",
    "client" => "Acme Lettings",
    "line_items" => [
      %{"description" => "Fit new door", "price" => "250"},
      %{"description" => "Paint hallway", "price" => "180.50"}
    ]
  }

  defp d(value), do: Decimal.new(value)

  defp totals(prices, opts \\ []) do
    Billing.totals(%Invoice{
      vat_enabled: Keyword.get(opts, :vat, true),
      vat_rate: d(Keyword.get(opts, :rate, "20")),
      line_items: Enum.map(prices, &%Billing.LineItem{price: &1 && d(&1)})
    })
  end

  describe "totals/1" do
    test "adds up the line items and adds VAT" do
      assert totals(["1300", "780"]) == %{
               subtotal: d("2080.00"),
               vat: d("416.00"),
               total: d("2496.00")
             }

      assert totals(["400"]).total == d("480.00")

      assert totals(["1250.50", "99.99"]) == %{
               subtotal: d("1350.49"),
               vat: d("270.10"),
               total: d("1620.59")
             }
    end

    test "rounds VAT to the nearest penny, half a penny up" do
      assert totals(["0.13"]).vat == d("0.03")
      assert totals(["1.10"], rate: "17.5").vat == d("0.19")
      assert totals(["0.10", "0.20"]).subtotal == d("0.30")
    end

    test "handles discounts, blank prices, and VAT turned off" do
      assert totals(["100", "-25.50"]).total == d("89.40")
      assert totals(["100", nil]).subtotal == d("100.00")

      assert totals(["99"], vat: false) == %{
               subtotal: d("99.00"),
               vat: d("0.00"),
               total: d("99.00")
             }

      assert totals([]).total == d("0.00")
    end

    test "matches whole-pence arithmetic on many invoices" do
      for seed <- 1..500 do
        :rand.seed(:exsss, {seed, seed, seed})
        pence = for _ <- 1..:rand.uniform(9), do: :rand.uniform(5_000_000)
        sum = Enum.sum(pence)
        vat = div(sum * 2000 + 5000, 10000)

        result =
          totals(
            Enum.map(pence, &(&1 |> Decimal.new() |> Decimal.div(100) |> Decimal.to_string()))
          )

        assert Decimal.equal?(result.subtotal, Decimal.div(sum, 100))
        assert Decimal.equal?(result.vat, Decimal.div(vat, 100))
        assert Decimal.equal?(result.total, Decimal.div(sum + vat, 100))
      end
    end
  end

  describe "next_number/1" do
    test "is one more than the highest number" do
      assert Billing.next_number(["359", "360", "12"]) == "361"
      assert Billing.next_number(["999", "no digits"]) == "1000"
      assert Billing.next_number([]) == "1"
    end

    test "keeps prefixes and leading zeros" do
      assert Billing.next_number(["INV-009"]) == "INV-010"
    end

    test "reads the numbers in the database" do
      {:ok, _} = Billing.create_invoice(@valid)
      assert Billing.next_number() == "362"
      assert Billing.new_invoice().number == "362"
    end
  end

  describe "invoices" do
    test "create_invoice/1 saves the line items in order" do
      assert {:ok, invoice} = Billing.create_invoice(@valid)
      invoice = Billing.get_invoice!(invoice.id)

      assert Enum.map(invoice.line_items, &{&1.position, &1.description, &1.price}) == [
               {0, "Fit new door", d("250.00")},
               {1, "Paint hallway", d("180.50")}
             ]

      assert Billing.totals(invoice).total == d("516.60")
    end

    test "prices can be typed with a pound sign and thousands separators" do
      {:ok, invoice} =
        Billing.create_invoice(%{
          @valid
          | "line_items" => [%{"description" => "Roof", "price" => "£1,250.50"}]
        })

      assert hd(invoice.line_items).price == d("1250.50")
    end

    test "unclear prices are refused" do
      for price <- ["1,50", "12x", "1.234"] do
        attrs = %{@valid | "line_items" => [%{"description" => "Roof", "price" => price}]}
        assert {:error, changeset} = Billing.create_invoice(attrs)
        assert %{line_items: [%{price: [_]}]} = errors_on(changeset)
      end
    end

    test "needs a number, a date and a client" do
      assert {:error, changeset} = Billing.create_invoice(%{})
      assert %{number: [_], issued_on: [_], client: [_]} = errors_on(changeset)
    end

    test "two invoices cannot share a number" do
      {:ok, _} = Billing.create_invoice(@valid)
      assert {:error, changeset} = Billing.create_invoice(@valid)
      assert "is already used by another invoice" in errors_on(changeset).number
    end

    test "the VAT rate must be between 0 and 100" do
      assert {:error, changeset} = Billing.create_invoice(Map.put(@valid, "vat_rate", "120"))
      assert %{vat_rate: [_]} = errors_on(changeset)
    end

    test "form params: rows are saved in the order shown, without removed or empty rows" do
      params =
        Map.merge(@valid, %{
          "line_items" => %{
            "0" => %{"description" => "First", "price" => "1"},
            "1" => %{"description" => "Removed", "price" => "2"},
            "2" => %{"description" => "", "price" => "", "work_date" => ""},
            "3" => %{"description" => "Last", "price" => "3"}
          },
          "line_items_sort" => ["3", "0", "1", "2"],
          "line_items_drop" => ["", "1"]
        })

      {:ok, invoice} = Billing.create_invoice(params)
      assert Enum.map(invoice.line_items, & &1.description) == ["Last", "First"]
    end

    test "update_invoice/2 replaces the line items" do
      {:ok, invoice} = Billing.create_invoice(@valid)
      invoice = Billing.get_invoice!(invoice.id)
      [door, _paint] = invoice.line_items

      {:ok, _} =
        Billing.update_invoice(invoice, %{
          "client" => "New name",
          "line_items" => %{
            "0" => %{"id" => door.id, "description" => "Fit two doors", "price" => "500"}
          }
        })

      invoice = Billing.get_invoice!(invoice.id)
      assert invoice.client == "New name"
      assert [%{id: id, description: "Fit two doors"}] = invoice.line_items
      assert id == door.id
    end

    test "list_invoices/0 puts the highest number first, and delete_invoice/1 removes one" do
      {:ok, a} = Billing.create_invoice(%{@valid | "number" => "9"})
      {:ok, b} = Billing.create_invoice(%{@valid | "number" => "10"})
      assert Enum.map(Billing.list_invoices(), & &1.number) == ["10", "9"]

      {:ok, _} = Billing.delete_invoice(b)
      assert Enum.map(Billing.list_invoices(), & &1.id) == [a.id]
    end
  end

  describe "business details" do
    test "there is always exactly one row" do
      details = Billing.get_business_details()
      assert Billing.get_business_details().id == details.id

      {:ok, _} = Billing.update_business_details(details, %{"sort_code" => "60-83-71"})
      assert Billing.get_business_details().sort_code == "60-83-71"
    end
  end
end

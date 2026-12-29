defmodule JbtInvoice.QuotesTest do
  use JbtInvoice.DataCase, async: true

  alias JbtInvoice.Quotes

  defp saved_quote(attrs) do
    {:ok, quote} =
      Quotes.create_quote(
        Map.merge(
          %{"number" => "97", "issued_on" => "2026-12-09", "client" => "8 Woodfield Avenue"},
          attrs
        )
      )

    Quotes.get_quote!(quote.id)
  end

  defp section(heading, price \\ nil),
    do: %{"kind" => "section", "heading" => heading, "body" => "Work", "price" => price}

  describe "parts/1" do
    test "a totals row adds up the section prices above it and ends the part" do
      quote =
        saved_quote(%{
          "items" => [
            section("Roof.", "8430"),
            section("Floor.", "8270"),
            section("Heating.", "3220"),
            %{"kind" => "totals"}
          ]
        })

      assert [part] = Quotes.parts(quote)
      assert Enum.map(part.sections, & &1.heading) == ["Roof.", "Floor.", "Heating."]
      assert Decimal.equal?(part.totals.subtotal, "19920")
      assert Decimal.equal?(part.totals.vat, "3984")
      assert Decimal.equal?(part.totals.total, "23904")
    end

    test "a price typed on the totals row is used instead of the section prices" do
      quote =
        saved_quote(%{
          "items" => [
            section("Roof."),
            section("Walls."),
            %{"kind" => "totals", "price" => "£157,050"}
          ]
        })

      assert [part] = Quotes.parts(quote)
      assert Decimal.equal?(part.totals.subtotal, "157050")
      assert Decimal.equal?(part.totals.total, "188460")
    end

    test "a quote can hold several estimates, and notes without totals" do
      quote =
        saved_quote(%{
          "items" => [
            section("Extension."),
            %{"kind" => "totals", "price" => "1000"},
            section("Not included"),
            %{"kind" => "page_break"},
            section("Extras.", "100.10"),
            %{"kind" => "totals"},
            section("Closing note")
          ]
        })

      parts = Quotes.parts(quote)
      assert Enum.map(parts, &length(&1.sections)) == [1, 1, 1, 1]
      assert [%{}, nil, %{}, nil] = Enum.map(parts, & &1.totals)
      # 1000 + 20% and 100.10 + 20% (20.02)
      assert Decimal.equal?(Quotes.grand_total(parts), "1320.12")
    end

    test "VAT can be turned off, and an empty quote is one empty part" do
      quote =
        saved_quote(%{
          "vat_enabled" => "false",
          "items" => [section("Roof.", "50"), %{"kind" => "totals"}]
        })

      assert [%{totals: totals}] = Quotes.parts(quote)
      assert Decimal.equal?(totals.vat, 0)
      assert Decimal.equal?(totals.total, "50")

      assert [%{sections: [], totals: nil}] = Quotes.parts(saved_quote(%{"number" => "98"}))
    end
  end

  describe "terms" do
    test "a new quote starts with a copy of the standard terms, if there are any" do
      assert %{terms: nil, terms_enabled: false} = Quotes.new_quote()

      {:ok, _} =
        JbtInvoice.Billing.update_business_details(JbtInvoice.Billing.get_business_details(), %{
          "quote_terms" => "Valid for 30 days.\n"
        })

      assert %{terms: "Valid for 30 days.", terms_enabled: true} = Quotes.new_quote()
    end

    test "terms print only when turned on and not blank" do
      assert Quotes.printed_terms(saved_quote(%{})) == nil

      on =
        saved_quote(%{
          "number" => "98",
          "terms" => "Valid for 30 days.",
          "terms_enabled" => "true"
        })

      assert Quotes.printed_terms(on) == "Valid for 30 days."

      off =
        saved_quote(%{
          "number" => "99",
          "terms" => "Valid for 30 days.",
          "terms_enabled" => "false"
        })

      assert Quotes.printed_terms(off) == nil

      blank = saved_quote(%{"number" => "100", "terms" => " ", "terms_enabled" => "true"})
      assert Quotes.printed_terms(blank) == nil
    end
  end

  describe "saving" do
    test "form rows are saved in the order shown, without removed or empty sections" do
      quote =
        saved_quote(%{
          "items" => %{
            "0" => section("Second"),
            "1" => section("First"),
            "2" => %{"kind" => "section", "heading" => " ", "body" => "", "price" => ""},
            "3" => %{"kind" => "totals", "price" => ""},
            "4" => section("Removed")
          },
          "items_sort" => ["1", "0", "2", "3", "4"],
          "items_drop" => ["", "4"]
        })

      assert Enum.map(quote.items, &{&1.kind, &1.heading}) ==
               [{"section", "First"}, {"section", "Second"}, {"totals", nil}]
    end

    test "numbers continue from the highest quote and cannot repeat" do
      assert Quotes.next_number() == "1"
      saved_quote(%{})
      assert Quotes.next_number() == "98"

      assert {:error, changeset} =
               Quotes.create_quote(%{
                 "number" => "97",
                 "issued_on" => "2026-12-10",
                 "client" => "x"
               })

      assert %{number: ["is already used by another quote"]} = errors_on(changeset)
    end

    test "a row must be a known kind" do
      assert {:error, changeset} =
               Quotes.create_quote(%{
                 "number" => "1",
                 "issued_on" => "2026-12-10",
                 "client" => "x",
                 "items" => [%{"kind" => "banner", "body" => "x"}]
               })

      refute changeset.valid?
    end
  end
end

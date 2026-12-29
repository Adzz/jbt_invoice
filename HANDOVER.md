# Handover notes

Written on 29 December 2026 for whoever picks this up next. Delete this file once it is dealt with.

## State

Set up and checked on this computer on 29 December 2026 (Elixir 1.18.2 / OTP 27 / Postgres 17.2):

- `mix setup` ran: database created and migrated, invoices 359 and 360 seeded, assets built.
- `mix precommit` is clean and all 31 tests pass.
- The list, editor and business details pages were opened in Chrome and look right.
- The printable page for invoice 360 was printed to PDF and compared with `invoices/JBT invoice 360 - Leapfrog Nursery.pdf`. Every element sits within about half a point of the reference, so no positions were changed. The sidebar grey and the orange are slightly different shades from the reference PDF, which is probably the PDF's colour conversion and was left alone.
- Page splitting was tested with 15 long line items: 5 pages on screen, 5 sheets in the printed PDF, no blank sheets, totals on the last page only.

Printing was tested with headless Chrome only, not from a real print window or in Safari or Firefox.

## Things to know

- The printable page is a plain controller page (`GET /invoices/:id`), reached by a full page load so the script in `invoice_page.js` runs. The list, editor and business details are LiveViews.
- Line items use `inputs_for` with `sort_param`/`drop_param`. `Billing.settle_line_items/1` turns the form's indexed params into an ordered list before saving and leaves out rows that were never filled in.
- Prices accept `£1,250.50` as well as `1250.50`. See `LineItem.tidy_price/1`.
- Printed amounts drop the pence when every amount on the invoice is a whole number of pounds, as the original invoices did.
- The page is forced to the light theme (`data-theme="light"` in `root.html.heex`). The generated dark theme block is still in `app.css` and unused.
- A single line item taller than the rows area (roughly 19 lines of description) is clipped, not split.
- The theme toggle and Phoenix home page from the generator were removed.

## Left to do

1. Commit the Phoenix app. Nothing outside the Node version is in git yet.
2. Delete the Node version (`server.js`, `app/`, `tests/`, `data/`). It is all in git history.
3. PDF download was deliberately left for later. For now the browser's print window makes the PDF.
4. Optional: pages before the last one leave the totals area empty, so a long invoice fits only about three long line items per page. The rows area could be taller on those pages.

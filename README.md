# JBT invoices

A small Phoenix app for making invoices in the JBT Renovations layout. You add line items, it works out the subtotal, VAT and total, gives each new invoice the next number, and shows a printable page. Invoices are stored in Postgres.

## Run it

### What to install first

| What | Version | Where to get it |
| --- | --- | --- |
| Elixir | 1.15 or newer (built on 1.18) | https://elixir-lang.org/install.html |
| Erlang/OTP | 25 or newer | Comes with Elixir in most installers. Otherwise https://www.erlang.org/downloads |
| PostgreSQL | 14 or newer | https://www.postgresql.org/download/ |
| Git | any | https://git-scm.com/downloads |

Node.js is not needed. Tailwind and esbuild are downloaded as standalone programs by `mix setup`.

On a Mac, the quickest way is [Homebrew](https://brew.sh):

    brew install elixir postgresql@17
    brew services start postgresql@17

[Postgres.app](https://postgresapp.com) is an alternative to the Homebrew Postgres if you prefer a menu bar app. Git comes with the Xcode command line tools (`xcode-select --install`).

If you manage versions with [asdf](https://asdf-vm.com) or [mise](https://mise.jdx.dev), install `erlang`, `elixir` and `postgres` with those instead.

On Windows and Linux, follow the Elixir and PostgreSQL links in the table.

Check that everything is there:

    elixir --version
    pg_isready

`pg_isready` should say the server is accepting connections. The first time you run a `mix` command it may ask to install Hex and Rebar, the Elixir package tools. Answer yes.

### Start the app

1. Check the database login in `config/dev.exs`. It expects the user `postgres` with the password `postgres` on `localhost`. Change it to match your Postgres.

2. Install the packages, create the database and load the starting data:

       mix setup

3. Start the app:

       mix phx.server

4. Open http://localhost:4000.

`mix setup` loads the business details and invoices 359 and 360 from `priv/repo/seed_data/`. It only fills in what is missing, so it is safe to run again.

## Make an invoice

1. Click **New invoice**. It takes the next number after your highest one. You can type over the number, and two invoices can't share one.
2. Fill in who it's for and add line items. The totals update as you type. VAT starts at 20%, and you can change the rate or untick it.
3. Click **Save invoice**. The printable page opens.
4. Click **Print or save as PDF**. In the print window, choose A4, no margins, and turn on background graphics so the dark sidebar prints.

If the line items don't fit on one page, they carry on to more pages, each with the sidebar and footer. The totals go on the last page.

Your bank and contact details are under **Business details**. They print on every invoice. Add your VAT number there to print it too.

## Where things are

- `lib/jbt_invoice/billing.ex` holds the invoice logic: totals, VAT rounding, numbering, saving.
- `lib/jbt_invoice/billing/` has the database schemas for invoices, line items and business details.
- `lib/jbt_invoice_web/live/` has the invoice list, the invoice editor and the business details page.
- `lib/jbt_invoice_web/controllers/invoice_html/show.html.heex` is the printable invoice. It is laid out in points on an A4 sheet to match the original InDesign design.
- `assets/js/invoice_page.js` splits long invoices across pages and runs the print button.
- `assets/css/app.css` has the invoice page styles at the bottom.
- `priv/static/fonts/` has League Gothic and Open Sans, both under the SIL Open Font License. `LeagueGothic-Oblique.ttf` is a slanted copy of the regular face, made for the "Invoice for:" line.
- `priv/static/images/jbt-logo.svg` is the logo, taken from the original InDesign file.

## Tests

    mix test

## The earlier version

`server.js`, `app/`, `tests/` and `data/` are the earlier Node version. The Phoenix app does not use them, so they can be deleted. `invoices/` holds the PDFs and InDesign files made before this app.

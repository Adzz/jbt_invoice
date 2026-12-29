# JBT invoices and quotes

A small Phoenix app for making invoices and quotes in the JBT Renovations layouts. You fill in the work and prices, it works out the subtotal, VAT and total, gives each new invoice or quote the next number, and shows a printable page. Everything is stored in Postgres.

## Run it

These steps are for a Mac.

### The quick way

1. Install [Homebrew](https://brew.sh) if you don't have it. It is one command, pasted into Terminal.
2. In Terminal, go to this folder and run:

       ./start.command

   You can also double-click `start.command` in Finder.

That one command does everything, and you run the same one every time you want to use the app:

- gets the latest version of the app with `git pull`
- installs Elixir with Homebrew if it is missing, and checks it is 1.15 or newer
- installs PostgreSQL 18 with Homebrew if it is missing, and starts it with `brew services start postgresql@18`
- adds the database login the app uses
- installs the app's packages, creates or updates the database, and loads the starting data
- starts the app and opens http://localhost:4000 in your browser

The first run downloads a lot and can take ten minutes or more. After that it takes a few seconds. Leave the Terminal window open while you use the app. To stop it, press Control-C twice or close the window.

### By hand

What you need:

| What | Version | Where to get it |
| --- | --- | --- |
| Homebrew | any | https://brew.sh |
| Elixir | 1.15 or newer (built on 1.18) | `brew install elixir`, or https://elixir-lang.org/install.html |
| Erlang/OTP | 25 or newer | Comes with Elixir from Homebrew. Otherwise https://www.erlang.org/downloads |
| PostgreSQL | 18 | `brew install postgresql@18`, or https://www.postgresql.org/download/ |
| Git | any | `xcode-select --install`, or https://git-scm.com/downloads |

Node.js is not needed. Tailwind and esbuild are downloaded as standalone programs by `mix setup`.

1. Install Elixir and PostgreSQL, and start PostgreSQL. It then starts by itself whenever the Mac is turned on:

       brew install elixir postgresql@18
       brew services start postgresql@18

2. Check they are there. Homebrew keeps this PostgreSQL's commands in their own folder, so use the full path:

       elixir --version
       $(brew --prefix postgresql@18)/bin/pg_isready -p 5433

   `pg_isready` should say the server is accepting connections.

3. The app logs in to the database as the user `postgres` with the password `postgres` on `localhost`, port `5433` (see `config/dev.exs`). Homebrew's PostgreSQL does not come with that login, so add it:

       $(brew --prefix postgresql@18)/bin/psql -p 5433 -d postgres -c "create role postgres with superuser login password 'postgres'"

4. Install the packages, create the database and load the starting data. If it asks to install Hex or Rebar, the Elixir package tools, answer yes:

       mix setup

5. Start the app:

       mix phx.server

6. Open http://localhost:4000.

`mix setup` loads the business details, the standard quote terms, invoices 359 and 360, and quote 97 from `priv/repo/seed_data/`. It only fills in what is missing, so it is safe to run again.

## Make an invoice

1. Click **New invoice**. It takes the next number after your highest one. You can type over the number, and two invoices can't share one.
2. Fill in who it's for and add line items. The totals update as you type. VAT starts at 20%, and you can change the rate or untick it.
3. Click **Save invoice**. The printable page opens.
4. Click **Print or save as PDF**. In the print window, choose A4, no margins, and turn on background graphics so the dark sidebar prints.

If the line items don't fit on one page, they carry on to more pages, each with the sidebar and footer. The totals go on the last page.

Your bank and contact details are under **Business details**. They print on every invoice. Add your VAT number there to print it too.

## Make a quote

1. Click **Quotes**, then **New quote**. It takes the next quote number. Quotes are numbered separately from invoices.
2. Fill in who or what the quote is for, such as the address of the job.
3. Add a **section** for each piece of work. The heading prints in bold at the start of the description, so type it as you want it to read, such as `Roof.`. Each line of the description prints as its own paragraph, and an empty line leaves a bigger gap. The price is optional.
4. A **totals** row prints the subtotal, VAT and total for the sections above it and ends the page. It adds up the section prices, or you can type one price for all of it. Add more sections and another totals row to put a second estimate in the same quote.
5. A **new page** row ends the page without totals. Use it after notes such as what is not included.
6. **Terms** print on a page of their own at the end. A new quote starts with a copy of your standard terms, which you can change for that quote or put back with **Use the standard terms**. Untick **End the quote with a terms page** to leave them off. Lines starting with a dash print as a list.
7. Use the arrows on each row to move it up or down. Click **Save quote**, then **Print or save as PDF**, with the same print settings as an invoice.

Long quotes carry on to more pages by themselves, and every page is numbered. The address and contact details in the orange sidebar come from **Business details**. Your standard quote terms are there too. Changing them only affects quotes you make afterwards.

## Where things are

- `lib/jbt_invoice/billing.ex` holds the invoice logic: totals, VAT rounding, numbering, saving.
- `lib/jbt_invoice/billing/` has the database schemas for invoices, line items and business details.
- `lib/jbt_invoice/quotes.ex` holds the quote logic, and `lib/jbt_invoice/quotes/` the schemas for quotes and their rows.
- `lib/jbt_invoice_web/live/` has the invoice and quote lists and editors, and the business details page.
- `lib/jbt_invoice_web/controllers/invoice_html/show.html.heex` is the printable invoice. It is laid out in points on an A4 sheet to match the original InDesign design.
- `lib/jbt_invoice_web/controllers/quote_html/show.html.heex` is the printable quote, laid out the same way.
- `assets/js/invoice_page.js` splits long invoices and quotes across pages and runs the print button.
- `assets/css/app.css` has the invoice and quote page styles at the bottom.
- `priv/static/fonts/` has League Gothic and Open Sans, both under the SIL Open Font License. `LeagueGothic-Oblique.ttf` is a slanted copy of the regular face, made for the "Invoice for:" line.
- `priv/static/images/jbt-logo.svg` is the logo, taken from the original InDesign file. `jbt-logo-white.svg` is the same logo in white, for the quote's orange sidebar.

## Tests

    mix test

## The earlier version

`server.js`, `app/`, `tests/` and `data/` are the earlier Node version. The Phoenix app does not use them, so they can be deleted. `invoices/` holds the PDFs and InDesign files made before this app.

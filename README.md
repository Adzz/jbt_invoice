# JBT invoice maker

Makes invoices in the JBT Renovations layout. You add line items, it works out the subtotal, VAT and total, gives each new invoice the next number, and saves the invoice as a PDF. Everything it saves stays in this folder.

## Run it

You need [Node.js](https://nodejs.org) version 18 or newer. Check with `node --version`. There is nothing else to install.

1. Open Terminal and go to this folder:

       cd ~/Projects/jbt_invoice

2. Start the program:

       node server.js

3. Your browser opens at http://localhost:4173. If it doesn't, open that address yourself.

Leave the Terminal window open while you work. Press Ctrl+C in it to stop the program.

If port 4173 is taken, pick another: `PORT=4174 node server.js`. To start without opening the browser, add `--no-open`.

## Make an invoice

1. Click **New invoice**. It takes the next number after your highest one. You can type over the number.
2. Fill in who it's for and add your line items. The totals update as you type. VAT starts at 20%, and you can change the rate or turn it off.
3. Click **Save as PDF**.

The invoice saves itself as you type, so there is no save button. Your bank and contact details are under **Your business and bank details** at the bottom of the form. Add your VAT number there to print it on every invoice.

## Where things are saved

| What | Where |
| --- | --- |
| PDFs | `invoices/`, named like `JBT invoice 361 - Client name.pdf` |
| Invoice details, one file each | `data/invoices/` |
| Your business and bank details | `data/business.json` |
| Deleted invoices | `data/deleted/` |

Saving a PDF for the same invoice number and client again replaces the earlier PDF. Deleting an invoice in the program moves its file to `data/deleted/`. It leaves any PDF where it is. To bring a deleted invoice back, move its file into `data/invoices/` and reload the page.

`data/business.json` holds your bank details. Bear that in mind before pushing this folder anywhere public.

## What's in the folder

- `server.js` runs the program on this computer and writes the files above. It only answers requests from this computer.
- `app/` is the page itself.
  - `index.html` is the page and its styles.
  - `app.js` handles the form, the preview, saving and the PDF.
  - `logic.js` holds the sums, the invoice numbering and the page layout.
  - `local.js` connects the page to `server.js`.
  - `logo.js` is the JBT logo as vector outlines, taken from the original InDesign file.
  - `fonts.js` holds League Gothic and Open Sans, cut down to Latin characters. Both are under the SIL Open Font License.
  - `jspdf.umd.min.js` is jsPDF 2.5.1 (MIT licence), which writes the PDF.
- `invoices/` also holds the blank template and invoice 360 as IDML files that InDesign can open.
- `tests/logic.test.cjs` checks the sums and the numbering.

## Tests

    node tests/logic.test.cjs

It prints `unit ok` when everything passes.

## The Claude version

The same invoice maker also runs as a Claude artifact: https://claude.ai/artifact/4wWcJNEJr5LjikPf7bqNjE

That version keeps its own separate list of invoices, so an invoice made there does not appear here, and the other way round.

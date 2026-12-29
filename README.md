# JBT invoice maker

An invoice maker in the JBT Renovations layout. You add line items, it works out the subtotal, VAT and total, gives each new invoice the next number, and saves the invoice as a PDF.

The live version runs as a Claude artifact: https://claude.ai/artifact/4wWcJNEJr5LjikPf7bqNjE

## What's here

- `app/` is the invoice maker's code.
  - `index.html` is the page and its styles.
  - `app.js` handles the form, the preview, saving and the PDF.
  - `logic.js` holds the sums, the invoice numbering and the page layout. It has no page access, so it can be tested alone.
  - `logo.js` is the JBT logo as vector outlines, taken from the original InDesign file.
  - `fonts.js` holds League Gothic and Open Sans, cut down to Latin characters. Both are under the SIL Open Font License.
  - `jspdf.umd.min.js` is jsPDF 2.5.1 (MIT licence), which writes the PDF.
- `invoices/` holds the blank template and invoice 360, each as a PDF and as an IDML file that InDesign can open.
- `tests/logic.test.cjs` checks the sums and the numbering.

## Running it

The app saves invoices and PDFs through Claude, so use the artifact link above. If you open `app/index.html` straight from this folder, you can fill in an invoice and see the preview, but nothing is saved and the PDF button does not work.

Saved invoices and your business details live in the artifact's own storage, not in this folder.

## Tests

    node tests/logic.test.cjs

It prints `unit ok` when everything passes.

// The printable invoice page: splits long invoices across A4 pages and wires up the print button.

// Moves the line items that don't fit on a page onto a copy of that page, and repeats
// until every row fits. Totals stay on the last page only.
function paginate(root) {
  let page = root.querySelector(".inv-page")
  if (!page) return

  for (;;) {
    const box = page.querySelector("[data-rows]")
    const rows = [...box.children]
    const boxTop = box.getBoundingClientRect().top
    const limit = box.clientHeight
    let cut = rows.findIndex(row => row.getBoundingClientRect().bottom - boxTop > limit + 0.5)
    if (cut === -1) break
    // A single row taller than the page still needs a page of its own.
    if (cut === 0) cut = 1
    if (cut >= rows.length) break

    const next = page.cloneNode(true)
    next.querySelector("[data-rows]").replaceChildren(...rows.slice(cut))
    page.after(next)
    page = next
  }

  const pages = [...root.querySelectorAll(".inv-page")]
  pages.forEach((p, i) => {
    const last = i === pages.length - 1
    p.querySelector("[data-totals]").hidden = !last
    const note = p.querySelector("[data-page-note]")
    note.hidden = pages.length === 1
    note.textContent = `Page ${i + 1} of ${pages.length}` + (last ? "" : ", continued on the next page")
    if (last) note.style.top = "562.9pt"
  })
}

// Shrinks a line of text until it fits its box, for long client names.
function fit(el) {
  let size = parseFloat(el.style.fontSize)
  const baseline = parseFloat(el.style.top) + size * 0.8675
  while (el.scrollWidth > el.clientWidth + 0.5 && size > 8) {
    size -= 0.5
    el.style.fontSize = `${size}pt`
    el.style.top = `${baseline - size * 0.8675}pt`
  }
}

export function setUpInvoicePage() {
  const root = document.querySelector("[data-invoice-pages]")
  if (!root) return

  document.querySelectorAll("[data-print]").forEach(button => button.addEventListener("click", () => window.print()))

  // Measure only once the invoice fonts have loaded, or the rows would be the wrong height.
  document.fonts.ready.then(() => {
    root.querySelectorAll("[data-fit]").forEach(fit)
    paginate(root)
    root.dataset.ready = "true"
  })
}

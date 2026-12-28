import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["container", "template", "subtotal", "discount", "tax", "total", "discountInput", "taxRateInput"]
  static values = { currency: { type: String, default: "IDR" } }

  connect() {
    this.recalculate()
  }

  addItem(event) {
    event.preventDefault()
    const uniqueKey = Date.now().toString()
    const html = this.templateTarget.innerHTML.replaceAll("NEW_RECORD", uniqueKey)
    this.containerTarget.insertAdjacentHTML("beforeend", html)
    this.recalculate()
  }

  removeItem(event) {
    event.preventDefault()
    const row = event.target.closest("[data-invoice-item-row]")
    if (!row) return

    const destroyInput = row.querySelector("input[name*='[_destroy]']")
    if (destroyInput && row.dataset.persisted === "true") {
      destroyInput.value = "1"
      row.classList.add("hidden")
    } else {
      row.remove()
    }

    this.recalculate()
  }

  recalculate() {
    let subtotal = 0

    this.containerTarget.querySelectorAll("[data-invoice-item-row]").forEach((row) => {
      if (row.classList.contains("hidden")) return

      const qty = parseFloat(row.querySelector("[data-quantity]")?.value || "0")
      const unitPrice = parseInt(row.querySelector("[data-unit-price]")?.value || "0", 10)
      const lineTotal = Number.isFinite(qty) && Number.isFinite(unitPrice) && qty > 0 && unitPrice >= 0
        ? Math.round(qty * unitPrice)
        : 0

      subtotal += lineTotal
      const lineDisplay = row.querySelector("[data-line-total]")
      if (lineDisplay) {
        lineDisplay.textContent = this.formatMoney(lineTotal)
      }
    })

    const rawDiscount = parseInt(this.hasDiscountInputTarget ? this.discountInputTarget.value || "0" : "0", 10)
    const discount = Number.isFinite(rawDiscount) ? Math.min(Math.max(rawDiscount, 0), subtotal) : 0
    const taxable = subtotal - discount

    const rawTaxRate = parseFloat(this.hasTaxRateInputTarget ? this.taxRateInputTarget.value || "0" : "0")
    const taxRateBps = Number.isFinite(rawTaxRate) ? Math.min(Math.max(Math.round(rawTaxRate * 100), 0), 10000) : 0
    const tax = Math.round((taxable * taxRateBps) / 10000)
    const total = taxable + tax

    if (this.hasSubtotalTarget) this.subtotalTarget.textContent = this.formatMoney(subtotal)
    if (this.hasDiscountTarget) this.discountTarget.textContent = `-${this.formatMoney(discount)}`
    if (this.hasTaxTarget) this.taxTarget.textContent = this.formatMoney(tax)
    if (this.hasTotalTarget) this.totalTarget.textContent = this.formatMoney(total)
  }

  formatMoney(amount) {
    const formatted = Math.abs(amount).toLocaleString("en-US")
    const prefix = this.currencyValue.toUpperCase() === "IDR" ? "Rp" : this.currencyValue.toUpperCase()
    const sign = amount < 0 ? "-" : ""
    return `${sign}${prefix} ${formatted}`
  }
}

import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.syncButtons()
  }

  toggle() {
    const isDark = document.documentElement.classList.toggle("dark")
    try {
      localStorage.setItem("theme", isDark ? "dark" : "light")
    } catch (_e) {
      // Ignore storage errors in restricted browsing contexts
    }
    this.syncButtons()
  }

  syncButtons() {
    const isDark = document.documentElement.classList.contains("dark")
    this.element.querySelectorAll("[data-theme-toggle]").forEach((button) => {
      button.setAttribute("aria-pressed", String(isDark))
      button.setAttribute("aria-label", isDark ? "Switch to light theme" : "Switch to dark theme")
    })
  }
}

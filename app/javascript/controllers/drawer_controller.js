import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["panel", "backdrop", "trigger", "closeButton", "content"]

  connect() {
    this.handleKeydown = (event) => {
      if (event.key === "Escape" && this.isOpen) {
        this.close()
      }
    }
    document.addEventListener("keydown", this.handleKeydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this.handleKeydown)
  }

  open() {
    this.panelTarget.classList.remove("-translate-x-full", "duration-200")
    this.panelTarget.classList.add("duration-300")
    this.panelTarget.setAttribute("aria-hidden", "false")
    this.backdropTarget.classList.remove("hidden")
    this.triggerTarget.setAttribute("aria-expanded", "true")

    if (this.hasContentTarget) {
      this.contentTarget.setAttribute("inert", "")
    }

    document.body.classList.add("overflow-hidden")

    if (this.hasCloseButtonTarget) {
      this.closeButtonTarget.focus()
    }
  }

  close() {
    this.panelTarget.classList.remove("duration-300")
    this.panelTarget.classList.add("-translate-x-full", "duration-200")
    this.panelTarget.setAttribute("aria-hidden", "true")
    this.backdropTarget.classList.add("hidden")
    this.triggerTarget.setAttribute("aria-expanded", "false")

    if (this.hasContentTarget) {
      this.contentTarget.removeAttribute("inert")
    }

    document.body.classList.remove("overflow-hidden")
    this.triggerTarget.focus()
  }

  get isOpen() {
    return !this.panelTarget.classList.contains("-translate-x-full")
  }
}

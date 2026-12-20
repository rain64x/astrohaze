import { Controller } from "@hotwired/stimulus"

// Switches between the dark "nightsky" theme and the light theme and remembers the choice.
// The saved theme is applied before first paint by an inline script in the layout.
export default class extends Controller {
  static targets = ["toggle"]
  static values = { dark: { type: String, default: "nightsky" }, light: { type: String, default: "light" } }

  connect() {
    this.#sync()
  }

  toggle() {
    const next = this.#current === this.lightValue ? this.darkValue : this.lightValue
    document.documentElement.dataset.theme = next
    try {
      localStorage.setItem("theme", next)
    } catch {
      // Storage can be unavailable (private mode); the theme still changes for this page.
    }
    this.#sync()
  }

  get #current() {
    return document.documentElement.dataset.theme || this.darkValue
  }

  #sync() {
    const light = this.#current === this.lightValue
    this.toggleTargets.forEach((el) => {
      el.setAttribute("aria-pressed", String(light))
      el.classList.toggle("swap-active", light)
    })
  }
}

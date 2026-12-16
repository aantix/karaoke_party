import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["button"]
  static values = { text: String }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
      this.say("Link copied")
    } catch {
      this.say("Copy it from the text above")
    }
  }

  say(message) {
    const original = this.buttonTarget.textContent
    this.buttonTarget.textContent = message
    setTimeout(() => { this.buttonTarget.textContent = original }, 1800)
  }
}

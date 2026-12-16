import { Controller } from "@hotwired/stimulus"

// Drops party photos and clips onto the screen, one polaroid at a time, while the
// dance floor music video plays. The server keeps the list of photos fresh through
// live refreshes; the polaroids themselves live in a frame those refreshes don't touch.
const SLOTS = [
  { left: "4vw", top: "16vh", tilt: "-6deg" },
  { left: "68vw", top: "20vh", tilt: "5deg" },
  { left: "36vw", top: "12vh", tilt: "-3deg" },
  { left: "10vw", top: "34vh", tilt: "7deg" },
  { left: "60vw", top: "38vh", tilt: "-5deg" }
]

export default class extends Controller {
  static targets = ["frame"]
  static values = { items: Array, every: { type: Number, default: 12000 } }

  connect() {
    this.shown = 0
    this.first = setTimeout(() => this.show(), 5000)
    this.timer = setInterval(() => this.show(), this.everyValue)
  }

  disconnect() {
    clearTimeout(this.first)
    clearInterval(this.timer)
  }

  show() {
    const items = this.itemsValue
    const onDanceFloor = this.element.closest("[data-phase]")?.dataset.phase === "jukebox"
    if (!items.length || !onDanceFloor || document.hidden) return

    // Newest photos come first in the list; walk through them all before repeating.
    const item = items[this.shown % items.length]
    const slot = SLOTS[this.shown % SLOTS.length]
    this.shown += 1

    const figure = document.createElement("figure")
    figure.className = "polaroid slide"
    figure.style.setProperty("--left", slot.left)
    figure.style.setProperty("--top", slot.top)
    figure.style.setProperty("--tilt", slot.tilt)

    const media = document.createElement(item.kind === "video" ? "video" : "img")
    media.src = item.url
    if (item.kind === "video") Object.assign(media, { muted: true, loop: true, autoplay: true, playsInline: true })
    const caption = document.createElement("figcaption")
    caption.textContent = item.caption

    figure.append(media, caption)
    this.frameTarget.append(figure)
    requestAnimationFrame(() => requestAnimationFrame(() => figure.classList.add("is-in")))
    setTimeout(() => figure.classList.add("is-out"), 8000)
    setTimeout(() => figure.remove(), 9200)
  }
}

import { Controller } from "@hotwired/stimulus"

// Drives the big screen. The server decides which phase the party is in and renders it;
// this controller reacts when a live refresh changes the phase: it crossfades the two
// YouTube players, speaks the MC's lines, runs the camera, and tells the server when a
// countdown runs out or a song ends. All visuals are CSS keyed off the rendered phase.

const FADE_MS = 2400
const VOLUME = { full: 100, background: 70, talkingOver: 22, callup: 45 }
const PLAYER = { ENDED: 0, PLAYING: 1, PAUSED: 2, BUFFERING: 3 }
// iPhones and iPads ignore volume changes from web pages, so fades become clean cuts there.
// A zero-length sound. Playing it during the host's first tap earns the right to play the MC's voice later.
const SILENCE = "data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA="
const IOS = /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1)

let youTubeApi
function loadYouTubeApi() {
  youTubeApi ||= new Promise((resolve) => {
    if (window.YT?.Player) return resolve(window.YT)
    const previous = window.onYouTubeIframeAPIReady
    window.onYouTubeIframeAPIReady = () => { previous?.(); resolve(window.YT) }
    const script = document.createElement("script")
    script.src = "https://www.youtube.com/iframe_api"
    document.head.appendChild(script)
  })
  return youTubeApi
}

export default class extends Controller {
  static targets = ["curtain", "startButton", "bgLayer", "nowPlaying", "cameraPip", "cameraVideo", "flash", "nudge", "kiosk", "kioskFrame"]
  static values = {
    phase: String, seq: Number, duration: Number, advanceUrl: String,
    video: String, performanceId: Number, playlist: String, request: Object,
    camera: Boolean, voice: Boolean, snapsUrl: String, kioskUrl: String, say: String, voiceUrl: String
  }

  connect() {
    this.live = false
    this.levels = new Map()
    this.fades = new Map()
    this.captureTimers = []
    this.playlistIndex = 0
    this.backgroundMode = null // "playlist" | "request" | null
    this.enteredAt = Date.now()
    this.voiceAudio = new Audio()
    this.buildPlayers()
    this.watchdog = setInterval(() => this.keepMusicAlive(), 6000)
  }

  disconnect() {
    clearInterval(this.watchdog)
    clearTimeout(this.timer)
    clearTimeout(this.stuckTimer)
    this.stopCapture()
    this.fades.forEach((timer) => clearInterval(timer))
    this.stream?.getTracks().forEach((track) => track.stop())
    this.hush()
    this.background?.destroy?.()
    this.karaoke?.destroy?.()
  }

  // ---- Start-up -----------------------------------------------------------

  async buildPlayers() {
    const api = await loadYouTubeApi()
    const playerVars = { autoplay: 0, controls: 0, disablekb: 1, fs: 0, iv_load_policy: 3, modestbranding: 1, playsinline: 1, rel: 0 }
    let waiting = 2
    const ready = () => { if (--waiting === 0) this.playersReady() }

    this.background = new api.Player("bg-player", {
      width: "100%", height: "100%", playerVars,
      events: { onReady: ready, onStateChange: (event) => this.backgroundChanged(event.data), onError: (event) => this.backgroundFailed(event.data) }
    })
    this.karaoke = new api.Player("karaoke-player", {
      width: "100%", height: "100%", playerVars,
      events: { onReady: ready, onStateChange: (event) => this.karaokeChanged(event.data), onError: (event) => this.karaokeFailed(event.data) }
    })
  }

  playersReady() {
    this.ready = true
    this.startButtonTarget.disabled = false
    this.startButtonTarget.textContent = "Start the party"
  }

  // Browsers only allow sound, speech and the camera after a tap, so the curtain's button unlocks all three.
  start() {
    if (!this.ready || this.live) return
    this.live = true
    this.curtainTarget.classList.add("is-open")
    window.speechSynthesis?.speak(new SpeechSynthesisUtterance(""))
    this.voiceAudio.src = SILENCE
    this.voiceAudio.play().catch(() => {})
    this.startCamera()
    this.setLevel(this.background, 0)
    this.setLevel(this.karaoke, 0)
    this.startBackground()
    this.enterPhase()
  }

  // ---- Phases -------------------------------------------------------------

  seqValueChanged() {
    if (this.live) this.enterPhase()
  }

  durationValueChanged() {
    this.armTimer()
  }

  // The host swapped playlists in the control room: switch as soon as it won't trample anything.
  playlistValueChanged(_current, previous) {
    if (!this.live || previous === undefined) return
    this.playlistIndex = 0
    if (this.backgroundMode === "request") {
      this.playlistIndex = -1 // the new playlist starts from the top once the request finishes
    } else if (this.phaseValue === "singing") {
      this.backgroundMode = null // loads fresh when the music comes back
    } else if (this.playlistValue) {
      this.playPlaylist()
      this.fade(this.background, this.backgroundLevel())
    } else {
      this.background.stopVideo()
      this.backgroundMode = null
      this.bgLayerTarget.classList.remove("is-playing")
      this.nowPlayingTarget.textContent = ""
    }
  }

  requestValueChanged() {
    if (!this.live || this.phaseValue === "singing" || this.backgroundBusy()) return
    if (this.playNextRequest()) this.fade(this.background, this.backgroundLevel())
  }

  enterPhase() {
    this.enteredAt = Date.now()
    this.stopCapture()
    this.hush()

    switch (this.phaseValue) {
      case "callup":
        this.stopKaraoke()
        this.resumeBackground(VOLUME.talkingOver)
        if (this.videoValue) this.karaoke.cueVideoById(this.videoValue) // start buffering the song early
        this.speak(() => { if (this.phaseValue === "callup") this.fade(this.background, VOLUME.callup, { ms: 800 }) })
        break
      case "singing":
        this.fade(this.background, 0, { then: () => { if (this.phaseValue === "singing") this.background.pauseVideo() } })
        this.startKaraoke()
        this.startCapture()
        break
      case "roast":
        this.stopKaraoke()
        this.resumeBackground(VOLUME.talkingOver)
        this.speak(() => { if (this.phaseValue !== "singing") this.fade(this.background, this.backgroundLevel(), { ms: 800 }) })
        break
      default: // jukebox and the scan-to-sing interstitial
        this.stopKaraoke()
        this.resumeBackground(VOLUME.background)
    }
    this.armTimer()
  }

  armTimer() {
    clearTimeout(this.timer)
    if (!this.live || this.durationValue <= 0) return
    const remaining = Math.max(1500, this.durationValue * 1000 - (Date.now() - this.enteredAt))
    this.timer = setTimeout(() => this.timeUp(), remaining)
  }

  timeUp() {
    // Let the MC finish the sentence before the screen moves on.
    const overtime = Date.now() - this.enteredAt - this.durationValue * 1000
    if (this.talking && overtime < 20000) {
      this.timer = setTimeout(() => this.timeUp(), 700)
      return
    }
    this.advance("timer")
  }

  advanceNow({ params }) {
    this.advance(params.event)
  }

  async advance(event) {
    if (this.advancing) return
    this.advancing = true
    const ok = await this.report(this.advanceUrlValue, "POST", { from: this.phaseValue, event })
    this.advancing = false
    if (!ok && event === "timer") this.timer = setTimeout(() => this.timeUp(), 3000)
  }

  // Tell the server something happened, then morph to whatever it says the party looks like now.
  async report(url, method, body) {
    const requestId = `${Date.now()}-${Math.random().toString(36).slice(2)}`
    window.Turbo?.session.recentRequests.add(requestId) // our own refresh below covers it; skip the broadcast echo
    try {
      const response = await fetch(url, {
        method,
        headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": this.csrfToken, "X-Turbo-Request-Id": requestId },
        body: JSON.stringify(body)
      })
      if (!response.ok) return false
      window.Turbo?.visit(window.location.href, { action: "replace" })
      return true
    } catch (error) {
      console.warn("Stage could not reach the server", error)
      return false
    }
  }

  // ---- Background music ---------------------------------------------------

  startBackground() {
    if (this.playNextRequest()) return
    if (this.playlistValue) this.playPlaylist()
  }

  playPlaylist() {
    this.backgroundMode = "playlist"
    this.background.loadPlaylist({ list: this.playlistValue, listType: "playlist", index: this.playlistIndex })
  }

  // Guest requests cut the line ahead of the host's playlist, one at a time.
  playNextRequest() {
    const request = this.requestValue
    if (!request?.videoId || request.id === this.requestId) return false
    this.backgroundMode = "request"
    this.requestId = request.id
    this.requestUrl = request.url
    this.background.loadVideoById(request.videoId)
    this.report(request.url, "PATCH", { status: "playing" })
    return true
  }

  resumeBackground(level) {
    if (this.backgroundMode) {
      try { this.background.playVideo() } catch { /* nothing loaded yet */ }
    } else {
      this.startBackground()
    }
    this.fade(this.background, level)
  }

  backgroundChanged(state) {
    if (state === PLAYER.PLAYING) {
      this.bgLayerTarget.classList.add("is-playing")
      this.nowPlayingTarget.textContent = this.background.getVideoData?.().title || ""
      if (this.backgroundMode === "playlist") {
        const index = this.background.getPlaylistIndex()
        if (index >= 0) this.playlistIndex = index
      }
      if (this.phaseValue === "singing" && !this.fades.has(this.background)) this.background.pauseVideo()
    } else if (state === PLAYER.ENDED) {
      this.backgroundEnded()
    }
  }

  backgroundEnded() {
    if (this.backgroundMode === "request" && this.requestUrl) {
      this.report(this.requestUrl, "PATCH", { status: "played" })
      this.requestUrl = null
    }
    if (this.playNextRequest()) return
    if (!this.playlistValue) {
      this.backgroundMode = null
      this.bgLayerTarget.classList.remove("is-playing")
      this.nowPlayingTarget.textContent = ""
    } else if (this.backgroundMode !== "playlist") {
      this.playlistIndex += 1
      this.playPlaylist()
    } // in playlist mode YouTube moves to the next video by itself
  }

  backgroundFailed(code) {
    console.warn(`Background video could not play (YouTube error ${code}); skipping it`)
    if (this.backgroundMode === "playlist") this.background.nextVideo()
    else this.backgroundEnded()
  }

  backgroundBusy() {
    const state = this.background?.getPlayerState?.()
    return state === PLAYER.PLAYING || state === PLAYER.BUFFERING || state === PLAYER.PAUSED
  }

  backgroundLevel() {
    return this.phaseValue === "callup" ? VOLUME.callup : VOLUME.background
  }

  // If the dance floor goes quiet for ~12 seconds (end of the playlist, a dead video), restart it.
  keepMusicAlive() {
    if (!this.live || this.phaseValue === "singing" || !this.background?.getPlayerState) return
    const state = this.background.getPlayerState()
    if (state === PLAYER.PLAYING || state === PLAYER.BUFFERING) { this.quietChecks = 0; return }

    this.quietChecks = (this.quietChecks || 0) + 1
    if (this.quietChecks < 2) return
    this.quietChecks = 0

    if (this.playNextRequest()) { /* a waiting request takes over */ }
    else if (state === PLAYER.PAUSED) this.background.playVideo()
    else if (this.playlistValue) {
      if (this.backgroundMode === "playlist") this.playlistIndex = 0
      this.playPlaylist()
    } else return
    this.fade(this.background, this.backgroundLevel())
  }

  // ---- Karaoke ------------------------------------------------------------

  startKaraoke() {
    if (!this.videoValue) return
    this.karaokeOn = true
    this.setLevel(this.karaoke, 0)
    const begin = () => {
      if (this.phaseValue !== "singing") return
      this.karaoke.loadVideoById(this.videoValue)
      this.fade(this.karaoke, VOLUME.full)
    }
    IOS ? setTimeout(begin, 400) : begin() // iOS plays one video at a time; give the pause a beat

    clearTimeout(this.stuckTimer)
    this.stuckTimer = setTimeout(() => {
      if (this.phaseValue === "singing" && this.karaoke.getPlayerState() !== PLAYER.PLAYING) this.nudgeTarget.hidden = false
    }, 7000)
  }

  stopKaraoke() {
    clearTimeout(this.stuckTimer)
    this.nudgeTarget.hidden = true
    if (!this.karaokeOn) return
    this.karaokeOn = false
    this.fade(this.karaoke, 0, { then: () => { if (!this.karaokeOn) this.karaoke.stopVideo() } })
  }

  karaokeChanged(state) {
    if (state === PLAYER.PLAYING) this.nudgeTarget.hidden = true
    if (state === PLAYER.ENDED && this.phaseValue === "singing") this.advance("ended")
  }

  // The video can't be embedded or was removed: send the singer back to pick another version.
  karaokeFailed(code) {
    console.warn(`Karaoke video could not play (YouTube error ${code})`)
    if (this.phaseValue === "callup" || this.phaseValue === "singing") this.advance("failed")
  }

  // Shown when a browser refuses to start the song without another tap.
  unstick() {
    this.nudgeTarget.hidden = true
    if (this.phaseValue === "singing") this.karaoke.playVideo()
    else this.background.playVideo()
  }

  // ---- Volume -------------------------------------------------------------

  setLevel(player, level) {
    this.levels.set(player, level)
    try { player.setVolume(level) } catch { /* player not ready */ }
  }

  fade(player, to, { ms = FADE_MS, then } = {}) {
    clearInterval(this.fades.get(player))
    this.fades.delete(player)
    const from = this.levels.get(player) ?? 0

    if (IOS || ms <= 0 || from === to) {
      this.setLevel(player, to)
      then?.()
      return
    }

    const steps = Math.max(1, Math.round(ms / 80))
    let step = 0
    const timer = setInterval(() => {
      step += 1
      this.setLevel(player, Math.round(from + (to - from) * (step / steps)))
      if (step >= steps) {
        clearInterval(timer)
        this.fades.delete(player)
        then?.()
      }
    }, 80)
    this.fades.set(player, timer)
  }

  // ---- The MC's voice -----------------------------------------------------

  // Says this phase's line, then calls `done`. With ElevenLabs configured the server hands
  // over a recording; otherwise the browser's own voice reads the text.
  speak(done) {
    const turn = (this.speechTurn = (this.speechTurn || 0) + 1)
    const finish = () => {
      if (turn !== this.speechTurn || !this.talking) return
      this.talking = false
      done?.()
    }
    if (!this.voiceValue || !(this.voiceUrlValue || this.sayValue)) { done?.(); return }

    this.talking = true
    setTimeout(finish, 45000) // never let a stuck voice hold up the show

    if (this.voiceUrlValue) {
      const audio = this.voiceAudio
      audio.onended = finish
      audio.onerror = () => { console.warn("The MC's voice recording could not be played"); finish() }
      audio.src = this.voiceUrlValue
      audio.play().catch(finish)
      return
    }

    const synth = window.speechSynthesis
    if (!synth) { finish(); return }
    const line = new SpeechSynthesisUtterance(this.sayValue)
    const english = synth.getVoices().filter((voice) => voice.lang?.startsWith("en"))
    line.voice = english.find((voice) => /Samantha|Google US English|Aria|Jenny/.test(voice.name)) || english[0] || null
    line.rate = 1.04
    line.pitch = 1.05
    line.onend = finish
    line.onerror = finish
    synth.speak(line)
  }

  // Stop talking mid-sentence (the phase moved on).
  hush() {
    this.speechTurn = (this.speechTurn || 0) + 1
    this.talking = false
    window.speechSynthesis?.cancel()
    if (this.voiceAudio) {
      this.voiceAudio.onended = this.voiceAudio.onerror = null
      this.voiceAudio.pause()
    }
  }

  // ---- Camera -------------------------------------------------------------

  async startCamera() {
    if (!this.cameraValue || !navigator.mediaDevices?.getUserMedia) return
    try {
      // Video only: opening the microphone makes some devices turn the music down.
      this.stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user", width: { ideal: 1280 }, height: { ideal: 720 } }, audio: false })
      this.cameraVideoTarget.srcObject = this.stream
      this.cameraPipTarget.classList.add("is-on")
      if (this.phaseValue === "singing") this.startCapture()
    } catch (error) {
      console.info("Camera unavailable, carrying on without photos", error)
    }
  }

  startCapture() {
    this.stopCapture()
    if (!this.stream) return
    const performanceId = this.performanceIdValue
    this.captureTimers = [
      setTimeout(() => this.takePhoto(performanceId), 9000),
      setTimeout(() => this.recordClip(performanceId), 24000),
      setTimeout(() => this.takePhoto(performanceId), 55000),
      setTimeout(() => this.recordClip(performanceId), 90000),
      setInterval(() => this.takePhoto(performanceId), 75000)
    ]
  }

  stopCapture() {
    this.captureTimers.forEach((timer) => { clearTimeout(timer); clearInterval(timer) })
    this.captureTimers = []
  }

  takePhoto(performanceId) {
    const video = this.cameraVideoTarget
    if (!video.videoWidth) return
    const scale = Math.min(1, 1280 / video.videoWidth)
    const canvas = document.createElement("canvas")
    canvas.width = Math.round(video.videoWidth * scale)
    canvas.height = Math.round(video.videoHeight * scale)
    canvas.getContext("2d").drawImage(video, 0, 0, canvas.width, canvas.height)
    canvas.toBlob((blob) => blob && this.upload(blob, "snap.jpg", performanceId), "image/jpeg", 0.86)

    this.flashTarget.classList.remove("is-firing")
    void this.flashTarget.offsetWidth // restart the flash animation
    this.flashTarget.classList.add("is-firing")
  }

  recordClip(performanceId) {
    if (!window.MediaRecorder) return
    const type = ["video/webm;codecs=vp9", "video/webm;codecs=vp8", "video/webm", "video/mp4"].find((candidate) => MediaRecorder.isTypeSupported(candidate))
    if (!type) return

    const recorder = new MediaRecorder(this.stream, { mimeType: type, videoBitsPerSecond: 1_500_000 })
    const chunks = []
    recorder.ondataavailable = (event) => { if (event.data.size) chunks.push(event.data) }
    recorder.onstop = () => {
      const mime = type.split(";")[0]
      this.upload(new Blob(chunks, { type: mime }), mime === "video/mp4" ? "clip.mp4" : "clip.webm", performanceId)
    }
    recorder.start()
    setTimeout(() => { if (recorder.state !== "inactive") recorder.stop() }, 4500)
  }

  upload(blob, filename, performanceId) {
    const form = new FormData()
    form.append("media", blob, filename)
    form.append("performance_id", performanceId)
    fetch(this.snapsUrlValue, { method: "POST", headers: { "X-CSRF-Token": this.csrfToken }, body: form })
      .catch((error) => console.warn("Photo upload failed", error))
  }

  // ---- "Add a song" panel on the shared screen ------------------------------

  openKiosk() {
    this.kioskFrameTarget.src = this.kioskUrlValue
    this.kioskTarget.showModal()
  }

  closeKiosk() {
    this.kioskTarget.close()
    this.kioskFrameTarget.removeAttribute("src")
  }

  get csrfToken() {
    return document.querySelector("meta[name='csrf-token']")?.content || ""
  }
}

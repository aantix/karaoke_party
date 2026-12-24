# Karaoke Party. Everyone's a headliner.

[The greatest karaoke spots in the U.S., according to Jim](#greatest-karaoke-spots-in-the-us-according-to-jim)

https://github.com/user-attachments/assets/e09e8eb0-bcf8-4b5e-94bc-c7a27eb30da2

A karaoke night that runs itself. One screen (laptop, tablet or phone, usually mirrored to a TV)
plays the music and runs the show; guests join from their phones with a QR code.

- Hosts sign up and can run as many parties as they like. Each party has its own link and QR code,
  a location, and the host's answer to "can highlights be posted on X, Instagram, TikTok or Facebook?"
  (the answer is recorded and shown to guests; the app does not post anything itself yet).
- Guests need no account. They search for a song, get in line, request dance floor tracks,
  and post messages that scroll along the bottom of the big screen.
- Between singers a YouTube playlist plays. When a singer is called up the music fades out,
  the karaoke video fades in, and the music returns when the song ends.
- The camera on the stage device takes photos and short clips of each singer. They show up in
  a slideshow over the dance floor video and in the party's photo album. The album is open to anyone
  with the party link unless the host switches on "Keep the photo album private".
- An AI MC (through [ruby_llm](https://rubyllm.com)) introduces singers, delivers a verdict after
  every song (a roast, or compliments if the host turns roasts off), picks the screen effect that
  goes with it, and heckles the room between songs.

## Screenshots

### The big screen (stage flow)

| Start curtain | Dance floor + MC banter |
| --- | --- |
| ![Start curtain](docs/screenshots/stage-0-curtain.png) | ![Dance floor with YouTube playlist and MC heckling](docs/screenshots/stage-1-dance-floor.png) |

| Singer call-up | Singing + live camera PIP |
| --- | --- |
| ![Singer call-up countdown](docs/screenshots/stage-2-call-up.png) | ![Karaoke video with live camera capture](docs/screenshots/stage-3-singing.png) |

| AI MC verdict & roast | Scan-to-sing interstitial |
| --- | --- |
| ![AI MC verdict with polaroid and emoji rain](docs/screenshots/stage-4-verdict.png) | ![Scan-to-sing QR screen](docs/screenshots/stage-5-scan-to-sing.png) |

| Back to the dance floor (polaroid slideshow) | Photo album |
| --- | --- |
| ![Dance floor with drifting singer polaroid](docs/screenshots/stage-6-back-to-dance-floor.png) | ![Party photo album](docs/screenshots/album.png) |

### Host control room & mobile playlist picker

| Host control room | Party settings | Dance floor playlist search (mobile) |
| --- | --- | --- |
| ![Host control room](docs/screenshots/host-control-room.png) | ![Party settings](docs/screenshots/host-settings.png) | <img src="docs/screenshots/phone-playlists.png" alt="Mobile dance floor playlist picker" width="240" /> |

## Run it

```sh
bin/setup            # install gems, create the database
bin/rails db:seed    # optional: a demo host and party (demo@example.com / karaoke-demo)
bin/dev              # app on http://localhost:3000
```

1. Sign in, create a party, and give it dance floor music: paste a YouTube playlist link, or search
   for a public playlist ("90s dance party") under "Dance floor playlist" in the party's control room.
   You can switch playlists any time, from any device you're signed in on; the stage changes over
   without interrupting a singer.
2. Open **the stage** on the device everyone can see, at `http://localhost:3000`, and press
   "Start the party". That one tap is what lets the browser play sound and use the camera.
3. Guests scan the QR code. On a home network the code points at this computer's local address,
   so phones need to be on the same Wi-Fi.

## Recommended living room setup

Two wireless mics, one mixer, one speaker, three cables. About $420 in total (Amazon prices, December 2026).

| What | Pick | Price |
| --- | --- | --- |
| Mixer | [Behringer Xenyx 1002SFX](https://www.amazon.com/dp/B0CBWZWNBM), with built-in reverb | $139 |
| Mics | [JBL Wireless Two Microphone System](https://www.amazon.com/dp/B08WHHWRST), two mics sharing one receiver | $90 |
| Speaker | [Alto TX410](https://www.amazon.com/dp/B0DJT9CX1N), 10" with its own amp | $149 |
| Laptop to mixer | [UGREEN 3.5mm to dual 1/4" cable, 6.6 ft](https://www.amazon.com/dp/B00ZKM3S4S) | $17 |
| Mixer to speaker | [Cable Matters 1/4" TRS cable, 15 ft](https://www.amazon.com/dp/B07PDNJS19) | $15 |
| Laptop to TV | [Highwings HDMI cable, 15 ft](https://www.amazon.com/dp/B0837K8Y14) | $10 |

```
mics  ~~~>  receiver  -->  mixer LINE IN 1
laptop headphone jack  -->  mixer 3/4       mixer MAIN OUT (left)  -->  speaker
laptop HDMI  ----------------------------------------------------->  TV (picture only)
```

### Hook it up

Start with every volume down and the speaker off.

1. **Mics:** charge the receiver, then plug it into **LINE IN** on mixer channel 1.
2. **Laptop sound:** run the UGREEN cable from the headphone jack to **both** channel 3/4 inputs, left and right.
3. **Speaker:** run the TRS cable from the mixer's left **MAIN OUT** to the speaker's input, and set the
   speaker's input switch to **line**. Turn the speaker on last.
4. **TV:** connect the HDMI cable, then choose **headphones** as the laptop's sound output. Laptops
   like to send sound to the TV instead.
5. **Turn on mono audio** in the laptop's accessibility settings, under Audio. With one speaker, half of a
   stereo song goes missing without it.
6. Open the stage, start the party, and bring up the music. Then bring up the mics until they sit just above it.
7. **Reverb:** turn up **FX** on channel 1 and **FX TO MAIN** a little. Everyone sounds better. Program 16 is a good start.

The music and the MC's voice both come out of the laptop, so that one cable carries the whole show.

### Good to know

- **Squealing?** Put the speaker in front of the singers, facing the crowd, and keep the mics from pointing at it.
- **Skip Bluetooth for the music.** It can lag behind the lyrics on the screen.
- **No headphone jack?** Use a USB-C to 3.5mm adapter.
- **Bigger room?** Add a second TX410 and TRS cable on the right **MAIN OUT**, and turn mono audio back off.

## Settings (environment variables)

| Variable | What it does |
| --- | --- |
| `ANTHROPIC_API_KEY`, `OPENAI_API_KEY` or `GEMINI_API_KEY` | Turns on the AI MC. With none set, a built-in joke book is used. |
| `PARTY_LLM_MODEL` | Model id for the MC. Defaults to `claude-opus-5-5` with an Anthropic key, otherwise ruby_llm's default. |
| `ELEVENLABS_API_KEY` | Gives the MC a real speaking voice (the key needs text-to-speech permission). Without it, the browser's built-in voice is used. |
| `ELEVENLABS_VOICE_ID`, `ELEVENLABS_MODEL` | Optional. Which ElevenLabs voice and model to use. Defaults: "Laura" and `eleven_v4`, falling back to `eleven_multilingual_v2` if that model is refused. |
| `YOUTUBE_API_KEY` | Optional. Uses the official YouTube search API (about 100 searches a day free). Without it, or when the quota runs out, the public results page is read instead. |
| `PARTY_BASE_URL` | The address to put in QR codes, if guests should use something other than the address the host is using. |

## Things YouTube decides, not us

- **Open the stage by name, not by number.** YouTube refuses to play most music, karaoke tracks
  included, inside a page opened by IP address (`127.0.0.1`, `192.168.x.x`). `localhost` and
  real domain names work. The app redirects `127.0.0.1` to `localhost` and warns on other IPs.
- **Some karaoke channels can't be used.** Sing King and KaraFun, among others, switch off
  playback on other websites. Search checks every result and only offers videos that will play.
  Sound Choice and Sunfly versions are ranked first when they exist.
- **iPhones and iPads cut instead of fade.** iOS ignores volume changes from web pages, so on
  those devices the music switches cleanly rather than crossfading.
- **The camera needs `localhost` or HTTPS.** Browsers only allow camera access on secure pages.

## How it's built

Rails 8.1, SQLite, Tailwind, Turbo and Stimulus.

- `Party#advance!` is the single place the show moves forward:
  dance floor → call-up → singing → verdict → scan-to-sing → dance floor.
- Every change inside a party broadcasts a Turbo refresh; pages morph in place. The stage's
  video players, camera and curtain are `data-turbo-permanent`, so refreshes never interrupt them.
- `stage_controller.js` is the only substantial JavaScript: it crossfades two YouTube players,
  runs the camera and the MC's voice, and reports "countdown finished" or "song ended" to the server.
- Effects, countdowns, the ticker and screen transitions are CSS (`app/assets/stylesheets/stage.css`).
  The server renders particle positions from a fixed seed so refreshes don't disturb animations.
- `Mc::Writer` builds the prompts, `Mc::Brain` calls the model, `Mc::Canned` is the joke book.
  Verdicts are written while the singer is still singing, so there is no wait when the song ends.
  The MC is held to one short line per joke: it drafts six and keeps the best.
- `Mc::Voice` turns each line into speech with ElevenLabs. Recordings are made as soon as a line
  is written and stored with the performance, so they play the moment the screen changes.
- `Youtube::Search` adds "karaoke" to the query, ranks, filters and caches results for two weeks.

Background jobs (AI writing, screen refreshes) run in-process in development. In production,
run `bin/jobs` alongside the web server.

## Tests

```sh
bin/rails test          # models, search, the MC, and every host and guest flow
bin/rails test:system   # drives the real stage in headless Chrome (needs internet for YouTube)
```

## Greatest karaoke spots in the U.S., according to Jim

- **Cat's Meow**, New Orleans, LA
- **Ozzie's**, Seattle, WA
- **The Bangkok Lounge**, Charleston, SC
- **Alice's Lounge**, Chicago, IL
- **The Mint Karaoke Lounge**, San Francisco, CA
- **Festa**, San Francisco, CA
- **Ramos Pizza**, Lincoln, NE

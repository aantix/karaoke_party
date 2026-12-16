# The MC's emergency joke book. Used when no AI key is configured, when the AI is
# slow or down, and to pad out anything it leaves blank. The party never waits on a network call.
module Mc
  module Canned
    extend self

    INTROS = [
      "%{singer} asked for this. Nobody else did. Let's go!",
      "Clear a path to the mic. %{singer} has something to prove.",
      "%{singer} has been warming up in the bathroom mirror for years for this moment.",
      "Ladies and gentlemen, lower your expectations and raise your glasses for %{singer}.",
      "The stage is hot, the bar is low, and %{singer} is about to trip over it with style.",
      "%{singer} picked \"%{song}\" on purpose. Sober? Unclear.",
      "Somewhere, the original artist just felt a chill. %{singer}, you're up!",
      "%{singer} told us this is their song. We'll be the judge of that.",
      "Phones out, everyone. %{singer} is about to become a group chat legend.",
      "No refunds, no encores, no mercy. Give it up for %{singer}!",
      "%{singer} is stepping up. Vocal cords are not covered by the host's insurance.",
      "This next singer needs no introduction, mostly because we couldn't think of one. %{singer}!",
      "Brace yourselves. %{singer} has chosen violence, and it's called \"%{song}\".",
      "%{singer}, the mic is yours. Use it responsibly. Or don't. That's funnier.",
      "Rumor has it %{singer} only sings this in the car with the windows up. Tonight, the windows are down."
    ].freeze

    ROASTS = [
      "%{singer} hit every note in \"%{song}\". Just not in the right order, key, or decade.",
      "That was brave. Not good, but brave. %{singer} sang \"%{song}\" like the lyrics owed them money.",
      "%{singer} didn't sing \"%{song}\" so much as hold it hostage for three and a half minutes.",
      "Somewhere a vocal coach woke up in a cold sweat and whispered \"%{singer}\".",
      "%{singer} found notes in \"%{song}\" that science hasn't named yet.",
      "The confidence of a headliner, the pitch of a smoke detector. Never change, %{singer}.",
      "We asked %{singer} for \"%{song}\". We got a dramatic reading with occasional yelling.",
      "%{singer} gave 110 percent. Unfortunately the song only needed about 40.",
      "%{singer} treated the melody as more of a suggestion. A bold, wrong suggestion.",
      "Auto-tune just filed for a restraining order against %{singer}.",
      "%{singer} sang \"%{song}\" the way a GPS says street names: confident and deeply incorrect.",
      "The lyrics were on the screen, %{singer}. Right there. In large type.",
      "%{singer} brought stadium energy to a living room song and honestly we're scared.",
      "Dogs within a three mile radius are now howling the chorus of \"%{song}\". Thanks, %{singer}.",
      "%{singer} warmed up for the key change and then simply declined to make it.",
      "%{singer}, that was parallel parking in front of a crowd, but out loud.",
      "%{singer} left it all on the stage. Somebody please go pick it up.",
      "\"%{song}\" has survived weddings and car commercials. It barely survived %{singer}.",
      "Technically that was singing. The same way a hot dog is technically a sandwich.",
      "%{singer} sang like nobody was listening. We regret to inform them that we all were.",
      "A for effort, %{singer}. The rest of the alphabet for accuracy.",
      "%{singer} started \"%{song}\" as a singer and finished it as a cautionary tale.",
      "We'd say %{singer} killed it, and \"%{song}\" would like to press charges.",
      "The high note saw %{singer} coming and left the building."
    ].freeze

    KUDOS = [
      "%{singer} just sang \"%{song}\" like it was written for them. Somebody call a talent scout.",
      "Goosebumps. Actual goosebumps. %{singer}, that was the real thing.",
      "%{singer} walked up as a guest and walked off as tonight's headliner.",
      "If \"%{song}\" had a hall of fame, %{singer} just got a plaque.",
      "That wasn't karaoke, that was a concert. Take a bow, %{singer}.",
      "%{singer} made that look easy and everyone still in line is now nervous.",
      "The room got louder, the lights got brighter. That's the %{singer} effect.",
      "%{singer} sang every word like they meant it, and now we mean it: incredible.",
      "Somebody check the speakers, because %{singer} just blew the roof off with \"%{song}\".",
      "Flawless commitment. %{singer} left nothing in the tank and we loved every second.",
      "%{singer}, that performance of \"%{song}\" deserves its own tour bus.",
      "New house rule: %{singer} is allowed to skip the line. That was that good."
    ].freeze

    ROAST_HEADLINES = [ "The verdict is in", "Well, that happened", "Thoughts and prayers", "Somebody had to say it",
                        "Bold choices were made", "A moment of silence", "The judges have notes", "Historic, sort of" ].freeze
    KUDOS_HEADLINES = [ "Standing ovation", "A star is born", "Absolute scenes", "Give them the crown",
                        "That's how it's done", "Certified banger" ].freeze

    ROAST_AWARDS = [ "Most Confident Wrong Notes", "The Participation Trophy", "Loudest, Not Bestest", "Key Change Survivor",
                     "Best Pointing at the Crowd", "Keep It in the Shower", "Bravest Song Choice",
                     "Most Lyrics Invented", "Golden Smoke Detector", "Outstanding Volume",
                     "Least Scared of the Original", "Best Unplanned Pause" ].freeze
    KUDOS_AWARDS = [ "Voice of the Night", "The Golden Mic", "Crowd Favorite", "Certified Showstopper",
                     "Record Deal Incoming", "Best Stage Presence", "The Encore Award" ].freeze

    ROAST_SCORES = %w[2/10 3/10 3.5/10 4/10 4.5/10 5/10 6/10 0.5/10].freeze
    KUDOS_SCORES = %w[10/10 11/10 9.9/10 10/10].freeze

    TICKERS = [
      "%{singer} has left the stage. The stage is recovering.",
      "Breaking: \"%{song}\" will never be the same after %{singer}.",
      "%{singer} is now available for weddings, funerals and apologies.",
      "Reminder that %{singer} chose \"%{song}\" of their own free will.",
      "%{singer}'s performance is being reviewed by the neighbors.",
      "Petition to give %{singer} a second mic so they can drop two."
    ].freeze

    BANTER = [
      "Nobody in line? Cowards. Scan the code and prove me wrong.",
      "The mic is lonely. It told me so.",
      "This song is a bop. You know what else is? You, on stage, in four minutes.",
      "Liquid courage counts as vocal training. Scan the code.",
      "Somebody request a power ballad before I pick one for you.",
      "I've heard the singing so far. Trust me, the bar is on the floor. Step over it.",
      "Duets are just karaoke with a witness. Grab a friend.",
      "Hydrate. Stretch. Choose a song you'll regret.",
      "The jukebox takes requests. So do I, but mine come with commentary.",
      "If you can talk, you can sing. Badly, but that's the whole point.",
      "Whoever's hovering by the snacks: I see you, and I see a singer.",
      "Dance break! Use it wisely. Or weirdly. Weirdly is better.",
      "Post a message for the big screen. Roast your friends. I'll allow it.",
      "Fun fact: nobody has ever regretted singing at a party. Do not look that up.",
      "The best seat in the house is the one holding the microphone.",
      "This is your sign. Literally, it's a sign on a screen. Go sing.",
      "The line is short. Your excuses are long. Fix one of those.",
      "Requests are open. Standards are not."
    ].freeze

    ROAST_EMOJIS = [ %w[🍅 🍅 🥫], %w[🔥 🧯 🚒], %w[😬 🫣 😵‍💫], %w[🎤 💀 🪦], %w[🐐 ❓ 🤔], %w[🚨 📢 🙉], %w[🧀 🧀 🐭] ].freeze
    KUDOS_EMOJIS = [ %w[🌟 ✨ 💫], %w[🌹 🌹 💐], %w[👑 💎 🏆], %w[❤️ 💖 😍], %w[🎉 🥳 🍾] ].freeze
    PALETTES = [ %w[#ff2e93 #ffe14d #17e0c7], %w[#ff8a1f #ffe14d #ff2e93], %w[#17e0c7 #7c4dff #ffe14d],
                 %w[#ff2e93 #7c4dff #17e0c7], %w[#ffe14d #ff8a1f #ffffff] ].freeze

    def intro(performance)
      fill(INTROS.sample, performance)
    end

    def verdict(performance)
      kudos = !performance.party.roasts_enabled?
      {
        "mode" => kudos ? "kudos" : "roast",
        "headline" => (kudos ? KUDOS_HEADLINES : ROAST_HEADLINES).sample,
        "roast" => fill((kudos ? KUDOS : ROASTS).sample, performance),
        "award" => (kudos ? KUDOS_AWARDS : ROAST_AWARDS).sample,
        "score" => (kudos ? KUDOS_SCORES : ROAST_SCORES).sample,
        "ticker" => fill(TICKERS.sample, performance),
        "effect" => (kudos ? %w[confetti fireworks rise spotlights] : Performance::EFFECTS).sample,
        "emojis" => (kudos ? KUDOS_EMOJIS : ROAST_EMOJIS).sample,
        "colors" => PALETTES.sample,
        "banner" => Performance::BANNERS.sample
      }
    end

    # Seeded so the same screen renders the same lines every time it refreshes.
    def banter(_party, seed: 0)
      BANTER.shuffle(random: Random.new(seed)).first(5)
    end

    private
      def fill(template, performance)
        format(template, singer: performance.singer_name, song: performance.song_name)
      end
  end
end

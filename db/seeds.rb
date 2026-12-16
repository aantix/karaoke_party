# A demo host and a party with a few people already in line, for trying the app locally:
#   bin/rails db:seed  →  sign in as demo@example.com / karaoke-demo
return unless Rails.env.development?

host = User.find_or_create_by!(email_address: "demo@example.com") do |user|
  user.name = "Demo Host"
  user.password = "karaoke-demo"
end

party = host.parties.find_or_create_by!(name: "Friday night warm-up") do |p|
  p.vibe = "A test run in the living room. Everyone here thinks they're better at singing than they are."
  p.playlist_url = "https://www.youtube.com/playlist?list=PLDEoYTx7cT4dC7dkTTYi1exK5iYVtBw0B"
  p.break_seconds = 45
end

if party.performances.none?
  [
    [ "Jim", "5yebPm09eM0", "Queen - Don't Stop Me Now (Karaoke Version)", "Zoom Karaoke Official", "Went to Ohio State and will not stop mentioning it" ],
    [ "Ana", "LMVCWpG0sEI", "ABBA - Dancing Queen", "Sunfly Karaoke Retro", "It's my birthday next week" ],
    [ "Grandma Jo", "4Vgstvv3u1M", "Neil Diamond - Sweet Caroline (Karaoke Version)", "Zoom Karaoke Official", nil ]
  ].each do |name, video_id, title, channel, note|
    party.performances.create!(guest: party.guests.named(name), video_id: video_id, title: title, channel: channel, note: note)
  end
  party.shouts.create!(guest: party.guests.named("Ana"), body: "Jim, we all heard you practicing in the bathroom")
  party.shouts.create!(guest: party.guests.named("Jim"), body: "Whoever picked this playlist owes us an apology")
end

puts "Demo party ready: sign in as demo@example.com / karaoke-demo (party code #{party.code})"

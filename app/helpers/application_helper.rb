require "socket"

module ApplicationHelper
  # The link guests use. A laptop serving on localhost is unreachable from phones,
  # so in that case the QR code points at the laptop's address on the local network instead.
  def party_join_url(party)
    "#{party_base_url}/p/#{party.code}"
  end

  def party_join_label(party)
    party_join_url(party).sub(%r{\Ahttps?://}, "")
  end

  def party_base_url
    return ENV["PARTY_BASE_URL"].chomp("/") if ENV["PARTY_BASE_URL"].present?
    return request.base_url unless request.host.in?(%w[localhost 127.0.0.1 0.0.0.0])

    lan = Socket.ip_address_list.find(&:ipv4_private?)&.ip_address
    lan ? "#{request.scheme}://#{lan}:#{request.port}" : request.base_url
  end

  def qr_svg(url, **options)
    svg = RQRCode::QRCode.new(url, level: :m).as_svg(viewbox: true, use_path: true, standalone: true, module_size: 4, offset: 0, color: "17043d")
    svg = svg.sub(/\A<\?xml[^>]*\?>\s*/, "")
    tag.div(svg.html_safe, **options.merge(role: "img", "aria-label": "QR code for #{url}"))
  end

  # Letters wrapped one by one so CSS can animate them in sequence, like lyrics lighting up.
  def lettered(text)
    safe_join(text.to_s.each_char.with_index.map { |char, index|
      char == " " ? tag.span(" ", class: "gap") : tag.span(char, style: "--i:#{index}")
    })
  end

  def worded(text)
    safe_join(text.to_s.split.each_with_index.map { |word, index| tag.span(word, style: "--i:#{index}") }, " ")
  end

  def snap_tag(snap, **options)
    if snap.video?
      tag.video(src: url_for(snap.media), muted: true, loop: true, autoplay: true, playsinline: true, preload: "metadata", **options)
    else
      image_tag(url_for(snap.media), alt: "", loading: "lazy", **options)
    end
  end

  # A full-screen particle effect, drawn entirely in CSS. The server picks every
  # position and speed from a fixed seed, so the screen re-renders identically on
  # each live refresh and running animations are never disturbed.
  def fx_layer(effect, seed:, emojis: [], colors: [])
    random = Random.new(seed)
    emojis = emojis.presence || %w[✨]
    colors = colors.presence || %w[#ff2e93 #ffe14d #17e0c7]

    particles =
      case effect
      when "rain", "rise"
        Array.new(34) do |i|
          tag.span(emojis[i % emojis.size], style: fx_style(random, x: random.rand(0..96), size: random.rand(3.0..7.5), dur: random.rand(3.5..7.5),
                                                                   delay: random.rand(0.0..5.0), drift: random.rand(-12..12), rot: random.rand(-360..360)))
        end
      when "confetti"
        Array.new(70) do |i|
          tag.i(style: fx_style(random, x: random.rand(0..99), size: random.rand(0.7..1.5), dur: random.rand(3.0..6.5), delay: random.rand(0.0..4.5),
                                        drift: random.rand(-16..16), rot: random.rand(360..1440), c: colors[i % colors.size]))
        end
      when "fireworks"
        Array.new(7) do |burst|
          x, y, delay = random.rand(10..90), random.rand(12..60), random.rand(0.0..2.6).round(2)
          tag.div(class: "burst", style: "--x:#{x}%;--y:#{y}%") do
            safe_join(Array.new(16) { |i| tag.i(style: "--a:#{i * 22.5}deg;--r:#{random.rand(9..17)}vmin;--delay:#{delay}s;--c:#{colors[(burst + i) % colors.size]}") })
          end
        end
      when "lasers"
        Array.new(9) do |i|
          tag.i(style: fx_style(random, x: 6 + i * 11, dur: random.rand(1.6..3.6), delay: random.rand(0.0..1.5), c: colors[i % colors.size]))
        end
      else # spotlights
        Array.new(4) do |i|
          tag.i(style: fx_style(random, x: -10 + i * 28, dur: random.rand(3.0..5.5), delay: random.rand(0.0..2.0), c: colors[i % colors.size]))
        end
      end

    kind = effect.in?(Performance::EFFECTS) ? effect : "spotlights"
    tag.div(safe_join(particles), class: "fx fx-#{kind}", "aria-hidden": true)
  end

  def tab_link(label, icon, tab, current)
    link_to crowd_root_path(code: @party.code, tab: tab), class: "tabbar-item #{'is-current' if tab == current}", "aria-current": (tab == current ? "page" : nil) do
      tag.span(icon, class: "tabbar-icon", "aria-hidden": true) + tag.span(label)
    end
  end

  private
    def fx_style(_random, x:, dur:, delay:, size: nil, drift: nil, rot: nil, c: nil)
      [ "--x:#{x}%", "--dur:#{dur.round(2)}s", "--delay:#{delay.round(2)}s",
        ("--size:#{size.round(2)}vmin" if size), ("--drift:#{drift}vw" if drift), ("--rot:#{rot}deg" if rot), ("--c:#{c}" if c) ].compact.join(";")
    end
end

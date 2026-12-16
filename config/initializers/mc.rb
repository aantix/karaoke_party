# The MC talks to an AI model through ruby_llm. Set one of these keys and the party gets
# fresh, custom material all night. With no key, the built-in joke book takes over.
#
#   ANTHROPIC_API_KEY, OPENAI_API_KEY or GEMINI_API_KEY   which provider to use
#   PARTY_LLM_MODEL                                       override the model (any id ruby_llm knows)
RubyLLM.configure do |config|
  config.anthropic_api_key = ENV["ANTHROPIC_API_KEY"] if ENV["ANTHROPIC_API_KEY"].present?
  config.openai_api_key = ENV["OPENAI_API_KEY"] if ENV["OPENAI_API_KEY"].present?
  config.gemini_api_key = ENV["GEMINI_API_KEY"] if ENV["GEMINI_API_KEY"].present?
  config.request_timeout = 60
end

Rails.application.configure do
  has_key = %w[ANTHROPIC_API_KEY OPENAI_API_KEY GEMINI_API_KEY].any? { |key| ENV[key].present? }
  default_model = ENV["ANTHROPIC_API_KEY"].present? ? "claude-opus-5-5" : nil # nil lets ruby_llm pick its default

  # The MC's speaking voice (ElevenLabs). Without a key the browser's built-in voice is used.
  #   ELEVENLABS_API_KEY     a key with text-to-speech permission
  #   ELEVENLABS_VOICE_ID    which voice (default: "Laura", upbeat with attitude)
  #   ELEVENLABS_MODEL       which model (default: eleven_v4, the most expressive)
  config.x.voice.api_key = ENV["ELEVENLABS_API_KEY"].presence
  config.x.voice.enabled = config.x.voice.api_key.present? && !Rails.env.test?
  config.x.voice.voice_id = ENV["ELEVENLABS_VOICE_ID"].presence || "FGY2WhTYpPnrIDTdsKH5"
  config.x.voice.model = ENV["ELEVENLABS_MODEL"].presence || "eleven_v4"

  # Tests never call a real model; they plug in Mc::Brain.backend instead.
  config.x.mc.enabled = has_key && !Rails.env.test?
  config.x.mc.model = ENV["PARTY_LLM_MODEL"].presence || default_model
end

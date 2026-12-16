require "net/http"

# Gives the MC a real voice through ElevenLabs text-to-speech. Returns MP3 bytes,
# or nil when no key is configured or anything goes wrong, in which case the screen
# simply shows the line without sound.
module Mc
  class Voice
    ENDPOINT = "https://api.elevenlabs.io/v1/text-to-speech".freeze
    SAFE_MODEL = "eleven_multilingual_v2".freeze # ElevenLabs' own default; used if the preferred model is refused
    LIVELY = { stability: 0.35, similarity_boost: 0.8, style: 0.5 }.freeze # low stability = more emotional range

    # Test seam: a callable taking the text and returning audio bytes.
    class_attribute :backend, default: nil

    class << self
      def enabled?
        backend.present? || Rails.configuration.x.voice.enabled
      end

      def speak(text)
        return nil unless enabled? && text.present?
        return backend.call(text) if backend

        config = Rails.configuration.x.voice
        audio, status = request(text, model: config.model, settings: LIVELY)
        # A refused model or setting shouldn't silence the party; a bad key will fail the same way twice.
        audio, = request(text, model: SAFE_MODEL, settings: nil) if audio.nil? && status != "401"
        audio
      rescue StandardError => error
        Rails.logger.warn("[MC voice] ElevenLabs call failed: #{error.class}: #{error.message}")
        nil
      end

      private
        def request(text, model:, settings:)
          config = Rails.configuration.x.voice
          uri = URI("#{ENDPOINT}/#{config.voice_id}?output_format=mp3_44100_128")
          body = { text: text, model_id: model, voice_settings: settings }.compact

          response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 30) do |http|
            http.post(uri.request_uri, body.to_json, "xi-api-key" => config.api_key, "Content-Type" => "application/json", "Accept" => "audio/mpeg")
          end
          return [ response.body, response.code ] if response.is_a?(Net::HTTPSuccess)

          Rails.logger.warn("[MC voice] ElevenLabs answered #{response.code} for #{model}: #{response.body.to_s.truncate(240)}")
          [ nil, response.code ]
        end
    end
  end
end

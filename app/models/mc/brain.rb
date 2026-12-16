# Thin wrapper around ruby_llm. Every call returns a Hash, or nil when the AI is
# switched off or anything at all goes wrong, so callers always have a clean fallback path.
module Mc
  class Brain
    # Test seam and escape hatch: a callable taking (system:, prompt:, schema:, image:) and returning a Hash.
    class_attribute :backend, default: nil

    class << self
      def enabled?
        backend.present? || Rails.configuration.x.mc.enabled
      end

      def ask(system:, prompt:, schema:, image: nil)
        return nil unless enabled?
        return backend.call(system: system, prompt: prompt, schema: schema, image: image)&.deep_stringify_keys if backend

        chat = RubyLLM.chat(model: Rails.configuration.x.mc.model).with_instructions(system).with_schema(schema)
        response = image ? chat.ask(prompt, with: image) : chat.ask(prompt)
        parsed = response.parsed
        parsed.is_a?(Hash) ? parsed.deep_stringify_keys : nil
      rescue StandardError => error
        Rails.logger.warn("[MC] AI call failed, using the joke book instead: #{error.class}: #{error.message}")
        nil
      end
    end
  end
end

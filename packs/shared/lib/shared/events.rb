module Shared
  class UnknownEvent < ArgumentError; end
  class InvalidPayload < ArgumentError; end

  # Contrato dos eventos entre módulos: nome do evento => campos obrigatórios.
  # Mudar um evento aqui é mudar o contrato entre módulos: faça com cuidado.
  module Events
    SCHEMAS = {
      "catalog.lesson.content_changed" => %i[lesson_id],
      "catalog.lesson.completed" => %i[lesson_id student_id],
      "assistant.question_asked" => %i[conversation_id lesson_id student_id],
      "assistant.answer_generated" => %i[message_id conversation_id lesson_id student_id status latency_ms has_sources],
      "assistant.feedback_given" => %i[message_id lesson_id student_id helpful]
    }.freeze

    def self.known?(name)
      SCHEMAS.key?(name.to_s)
    end

    def self.validate!(name, payload)
      required = SCHEMAS.fetch(name.to_s) { raise UnknownEvent, "evento desconhecido: #{name}" }
      missing = required - payload.keys
      raise InvalidPayload, "evento #{name} sem os campos: #{missing.join(', ')}" if missing.any?
    end
  end
end

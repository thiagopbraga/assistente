module Analytics
  class Event < ApplicationRecord
    # Os eventos que o analytics acompanha (o app assina estes no event_subscriptions.rb).
    # O banco também barra outros nomes (check constraint analytics_events_name_tracked).
    TRACKED = %w[
      assistant.question_asked
      assistant.answer_generated
      assistant.feedback_given
      catalog.lesson.completed
    ].freeze

    validates :name, inclusion: { in: TRACKED }
    validates :occurred_at, presence: true

    scope :named, ->(name) { where(name: name) }

    # Guarda a cópia de um evento de outro módulo: os campos de filtro em colunas e o payload
    # inteiro em data. occurred_at é a hora do evento, não a hora em que foi gravado.
    def self.record(name, payload, occurred_at:)
      create!(
        name:, occurred_at:, data: payload,
        lesson_id: payload[:lesson_id], student_id: payload[:student_id], message_id: payload[:message_id]
      )
    end
  end
end

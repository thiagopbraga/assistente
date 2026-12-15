module Analytics
  class Event < ApplicationRecord
    # Os eventos que o analytics acompanha (o app assina estes no event_subscriptions.rb).
    TRACKED = %w[
      assistant.question_asked
      assistant.answer_generated
      assistant.feedback_given
      catalog.lesson.completed
    ].freeze

    validates :name, inclusion: { in: TRACKED }
    validates :occurred_at, presence: true

    scope :named, ->(name) { where(name: name) }
  end
end

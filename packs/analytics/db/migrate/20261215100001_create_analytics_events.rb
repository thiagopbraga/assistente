class CreateAnalyticsEvents < ActiveRecord::Migration[8.1]
  def change
    # A cópia do analytics de tudo o que aconteceu (State Isolation): os outros módulos
    # avisam por eventos, e o analytics guarda do jeito que precisa para contar.
    create_table :analytics_events do |t|
      t.string :name, null: false          # ex.: "assistant.answer_generated"
      t.bigint :lesson_id
      t.string :student_id
      t.bigint :message_id
      t.jsonb :data, null: false, default: {} # o payload inteiro do evento
      t.datetime :occurred_at, null: false  # quando aconteceu (não quando o job gravou)

      t.timestamps

      # Os eventos que o analytics acompanha (Analytics::Event::TRACKED).
      t.check_constraint "name IN ('assistant.question_asked', 'assistant.answer_generated', " \
                         "'assistant.feedback_given', 'catalog.lesson.completed')", name: "analytics_events_name_tracked"
    end

    add_index :analytics_events, %i[name occurred_at]
    add_index :analytics_events, :lesson_id
  end
end

require "test_helper"

# O app liga os eventos dos outros módulos ao analytics (config/initializers/event_subscriptions.rb).
class AnalyticsWiringTest < ActiveJob::TestCase
  test "cada evento acompanhado vira um RecordEventJob na fila analytics" do
    assert_enqueued_with(job: Analytics::RecordEventJob, queue: "analytics") do
      Shared::EventBus.publish("catalog.lesson.completed", lesson_id: 1, student_id: "aluno-1")
    end
  end

  test "de ponta a ponta: o evento publicado acaba na tabela do analytics" do
    perform_enqueued_jobs do
      Shared::EventBus.publish("assistant.feedback_given", message_id: 9, lesson_id: 1, student_id: "aluno-1", helpful: true)
    end

    event = Analytics::Event.named("assistant.feedback_given").sole
    assert_equal [ 9, true ], [ event.message_id, event.data["helpful"] ]
  end

  test "eventos que o analytics não acompanha não geram job" do
    assert_no_enqueued_jobs(only: Analytics::RecordEventJob) do
      Shared::EventBus.publish("catalog.lesson.content_changed", lesson_id: 1)
    end
  end
end

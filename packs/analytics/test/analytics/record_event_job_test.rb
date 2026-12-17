require "test_helper"

class RecordEventJobTest < ActiveJob::TestCase
  test "guarda o evento com os campos principais em colunas e o payload inteiro em data" do
    at = Time.zone.parse("2026-12-15 10:00:00")
    payload = { message_id: 5, conversation_id: 2, lesson_id: 3, student_id: "aluno-1", status: "answered", latency_ms: 1200, has_sources: true }

    Analytics::RecordEventJob.perform_now("assistant.answer_generated", payload, at)

    event = Analytics::Event.last
    assert_equal [ "assistant.answer_generated", 3, "aluno-1", 5, at ], [ event.name, event.lesson_id, event.student_id, event.message_id, event.occurred_at ]
    assert_equal 1200, event.data["latency_ms"]
  end

  test "roda na fila analytics" do
    assert_equal "analytics", Analytics::RecordEventJob.new.queue_name
  end

  test "não aceita eventos que o analytics não acompanha" do
    assert_raises(ActiveRecord::RecordInvalid) do
      Analytics::RecordEventJob.perform_now("catalog.lesson.content_changed", { lesson_id: 1 }, Time.current)
    end
  end

  test "o banco também recusa eventos que o analytics não acompanha" do
    assert_raises(ActiveRecord::StatementInvalid) do
      Analytics::Event.insert_all!([ { name: "catalog.lesson.content_changed", data: {}, occurred_at: Time.current } ])
    end
  end
end

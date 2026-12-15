require "test_helper"

class MetricsTest < ActiveSupport::TestCase
  def event(name, at: Time.current, **payload)
    Analytics::Event.create!(name: name, lesson_id: payload[:lesson_id], student_id: payload[:student_id],
                             message_id: payload[:message_id], data: payload, occurred_at: at)
  end

  def answer(message_id, status, latency_ms, has_sources: status == "answered")
    event("assistant.answer_generated", message_id: message_id, conversation_id: 1, lesson_id: 1, student_id: "a",
                                        status: status, latency_ms: latency_ms, has_sources: has_sources)
  end

  test "sem eventos, tudo zerado e as taxas vazias" do
    report = Analytics::Metrics.new.call

    assert_equal [ 0, 0, nil, nil ], [ report.questions, report.answers, report.latency_p50_ms, report.rate(report.with_sources) ]
  end

  test "conta respostas por status, com fonte e a latência p50/p95 das respondidas" do
    3.times { |i| event("assistant.question_asked", conversation_id: 1, lesson_id: 1, student_id: "a#{i}") }
    answer(1, "answered", 1000)
    answer(2, "answered", 3000)
    answer(3, "not_found", 500)
    answer(4, "failed", 120_000)

    report = Analytics::Metrics.new.call

    assert_equal 3, report.questions
    assert_equal({ "answered" => 2, "not_found" => 1, "failed" => 1 }, report.by_status)
    assert_equal 0.5, report.rate(report.with_sources)
    assert_equal 2000, report.latency_p50_ms # só as respondidas: mediana de 1000 e 3000
    assert_equal 2900, report.latency_p95_ms
  end

  test "feedback: vale o último voto de cada mensagem" do
    event("assistant.feedback_given", message_id: 1, lesson_id: 1, student_id: "a", helpful: true, at: 2.minutes.ago)
    event("assistant.feedback_given", message_id: 1, lesson_id: 1, student_id: "a", helpful: false, at: 1.minute.ago)
    event("assistant.feedback_given", message_id: 2, lesson_id: 1, student_id: "b", helpful: true)

    report = Analytics::Metrics.new.call

    assert_equal [ 1, 1 ], [ report.helpful, report.not_helpful ]
  end

  test "separa as conclusões de quem perguntou na aula das de quem não perguntou" do
    event("assistant.question_asked", conversation_id: 1, lesson_id: 1, student_id: "perguntou")
    event("catalog.lesson.completed", lesson_id: 1, student_id: "perguntou")
    event("catalog.lesson.completed", lesson_id: 2, student_id: "perguntou") # perguntou em outra aula
    event("catalog.lesson.completed", lesson_id: 1, student_id: "calado")

    report = Analytics::Metrics.new.call

    assert_equal [ 1, 2 ], [ report.completions_with_assistant, report.completions_without_assistant ]
  end
end

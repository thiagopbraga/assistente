require "test_helper"

class EventBusTest < ActiveSupport::TestCase
  setup { @subscribers = [] }
  teardown { @subscribers.each { |subscriber| Shared::EventBus.unsubscribe(subscriber) } }

  test "entrega o payload aos assinantes" do
    received = []
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| received << payload }

    Shared::EventBus.publish("catalog.lesson.completed", lesson_id: 1, student_id: "abc")

    assert_equal 1, received.size
    assert_equal 1, received.first[:lesson_id]
    assert_equal "abc", received.first[:student_id]
  end

  test "evento desconhecido levanta erro" do
    assert_raises(Shared::UnknownEvent) { Shared::EventBus.publish("nao.existe", id: 1) }
    assert_raises(Shared::UnknownEvent) { Shared::EventBus.subscribe("nao.existe") { } }
  end

  test "payload sem campo obrigatório levanta erro" do
    error = assert_raises(Shared::InvalidPayload) do
      Shared::EventBus.publish("catalog.lesson.completed", lesson_id: 1)
    end
    assert_match "student_id", error.message
  end

  test "erro em um assinante não chega a quem publicou" do
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.content_changed") { |_payload| raise "defeito no assinante" }
    delivered = []
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.content_changed") { |payload| delivered << payload }

    assert_nothing_raised { Shared::EventBus.publish("catalog.lesson.content_changed", lesson_id: 7) }
    assert_equal [ 7 ], delivered.map { |payload| payload[:lesson_id] }
  end
end

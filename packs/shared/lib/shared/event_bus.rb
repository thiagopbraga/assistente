module Shared
  # Barramento de eventos entre módulos, em cima do ActiveSupport::Notifications.
  #
  #   Shared::EventBus.publish("catalog.lesson.completed", lesson_id: 1, student_id: "abc")
  #   Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| ... }
  #
  # Os assinantes rodam no mesmo processo, na hora. Por isso, um assinante de
  # verdade só enfileira um job (perform_later) e volta rápido.
  module EventBus
    def self.publish(name, **payload)
      Events.validate!(name, payload)
      Rails.logger.info("module=#{name.split('.').first} event=#{name} payload=#{payload.to_json}")
      ActiveSupport::Notifications.instrument(name, payload)
    end

    def self.subscribe(name, &handler)
      raise UnknownEvent, "evento desconhecido: #{name}" unless Events.known?(name)

      ActiveSupport::Notifications.subscribe(name) do |event|
        handler.call(event.payload)
      rescue => error
        # Um assinante com defeito não pode derrubar quem publicou o evento.
        Rails.error.report(error, handled: true, context: { event: name })
      end
    end

    def self.unsubscribe(subscriber)
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end
  end
end

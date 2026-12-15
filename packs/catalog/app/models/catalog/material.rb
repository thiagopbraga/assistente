module Catalog
  class Material < ApplicationRecord
    belongs_to :lesson

    enum :kind, { markdown: "markdown", text: "text" }, default: "markdown", validate: true

    validates :title, :body, presence: true

    # O texto do material faz parte do conteúdo da aula: avisa quando muda.
    after_commit :publish_content_changed

    private
      def publish_content_changed
        Shared::EventBus.publish("catalog.lesson.content_changed", lesson_id:)
      end
  end
end

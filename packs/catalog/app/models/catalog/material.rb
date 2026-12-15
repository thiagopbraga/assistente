module Catalog
  class Material < ApplicationRecord
    belongs_to :lesson

    enum :kind, { markdown: "markdown", text: "text" }, default: "markdown", validate: true

    validates :title, :body, presence: true

    # O texto do material faz parte do conteúdo da aula: avisa quando muda.
    after_commit :publish_content_changed, if: :content_changed?

    private
      def content_changed?
        destroyed? || saved_change_to_title? || saved_change_to_body? || saved_change_to_lesson_id?
      end

      # Se o material trocou de aula, as duas aulas mudaram de conteúdo.
      def publish_content_changed
        [ lesson_id, lesson_id_before_last_save ].compact.uniq.each do |id|
          Shared::EventBus.publish("catalog.lesson.content_changed", lesson_id: id)
        end
      end
  end
end

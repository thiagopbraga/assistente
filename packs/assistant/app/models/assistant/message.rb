module Assistant
  class Message < ApplicationRecord
    # Limite da pergunta do aluno. O banco também barra perguntas maiores (check constraint
    # assistant_messages_content_length). A resposta do modelo não tem esse limite.
    MAX_LENGTH = 1000

    belongs_to :conversation
    has_many :sources, -> { order(:position) }, class_name: "MessageSource", dependent: :destroy

    enum :role, { user: "user", assistant: "assistant" }, validate: true

    normalizes :content, with: ->(content) { content.strip }

    validates :content, presence: { message: "Escreva uma pergunta antes de enviar." }
    validates :content, length: { maximum: MAX_LENGTH, message: "A pergunta pode ter no máximo #{MAX_LENGTH} caracteres." },
                        if: :user?

    # Guarda uma cópia de cada trecho citado (Assistant::Passage), na ordem, com o link da aula
    # como ele é agora (sem link se a aula não está mais no catálogo).
    def cite(passages)
      passages.each_with_index do |passage, position|
        sources.create!(
          position:, lesson_id: passage.lesson_id, lesson_title: passage.lesson_title,
          lesson_url: Assistant.lesson_info(passage.lesson_id)&.url,
          start_seconds: passage.start_seconds, content: passage.content
        )
      end
    end
  end
end

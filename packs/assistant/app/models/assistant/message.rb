module Assistant
  class Message < ApplicationRecord
    include Answerable
    include Votable

    # Limite da pergunta do aluno. O banco também barra perguntas maiores (check constraint
    # assistant_messages_content_length). A resposta do modelo não tem esse limite.
    MAX_LENGTH = 1000

    belongs_to :conversation
    has_many :sources, -> { order(:position) }, class_name: "MessageSource", dependent: :destroy

    enum :role, { user: "user", assistant: "assistant" }, validate: true
    # O ciclo da resposta do assistente: nasce pending (na fila), vira streaming quando um job
    # a pega e termina answered, not_found ou failed. A pergunta do aluno não tem status.
    enum :status, { pending: "pending", streaming: "streaming", answered: "answered", not_found: "not_found", failed: "failed" },
         validate: { allow_nil: true }

    normalizes :content, with: ->(content) { content.strip }

    # O texto da pergunta é validado; a resposta do assistente nasce vazia e é preenchida depois.
    validates :content, presence: { message: "Escreva uma pergunta antes de enviar." }, if: :user?
    validates :content, length: { maximum: MAX_LENGTH, message: "A pergunta pode ter no máximo #{MAX_LENGTH} caracteres." },
                        if: :user?
    validates :status, presence: true, if: :assistant?
    validates :status, absence: true, if: :user?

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

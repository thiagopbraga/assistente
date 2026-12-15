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
  end
end

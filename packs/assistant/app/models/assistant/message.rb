module Assistant
  class Message < ApplicationRecord
    # O banco também barra textos maiores (check constraint assistant_messages_content_length).
    MAX_LENGTH = 1000

    belongs_to :conversation

    enum :role, { user: "user", assistant: "assistant" }, validate: true

    normalizes :content, with: ->(content) { content.strip }

    validates :content, presence: { message: "Escreva uma pergunta antes de enviar." },
                        length: { maximum: MAX_LENGTH, message: "A pergunta pode ter no máximo #{MAX_LENGTH} caracteres." }
  end
end

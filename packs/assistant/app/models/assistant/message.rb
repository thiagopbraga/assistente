module Assistant
  class Message < ApplicationRecord
    # Limite da pergunta do aluno. O banco também barra perguntas maiores (check constraint
    # assistant_messages_content_length). A resposta do modelo não tem esse limite.
    MAX_LENGTH = 1000

    belongs_to :conversation
    has_many :sources, -> { order(:position) }, class_name: "MessageSource", dependent: :destroy

    enum :role, { user: "user", assistant: "assistant" }, validate: true
    # A resposta do assistente nasce pending (na fila), vira streaming quando o modelo começa
    # a escrever e termina answered, not_found ou failed. A pergunta do aluno já nasce answered.
    enum :status, { pending: "pending", streaming: "streaming", answered: "answered", not_found: "not_found", failed: "failed" },
         validate: true

    normalizes :content, with: ->(content) { content.strip }

    # O texto da pergunta é validado; a resposta do assistente nasce vazia e é preenchida depois.
    validates :content, presence: { message: "Escreva uma pergunta antes de enviar." }, if: :user?
    validates :content, length: { maximum: MAX_LENGTH, message: "A pergunta pode ter no máximo #{MAX_LENGTH} caracteres." },
                        if: :user?

    # A resposta ainda está sendo preparada?
    def generating?
      pending? || streaming?
    end

    # Passou do tempo e nada chegou (o worker caiu, por exemplo)? A tela avisa em vez de "pensar" para sempre.
    def expired?
      generating? && created_at < Assistant.answer_timeout.seconds.ago
    end

    # Grava a resposta pronta (Assistant::Answer) e as fontes citadas, juntas.
    def finish_with!(answer)
      transaction do
        update!(content: answer.text, status: answer.status)
        cite(answer.sources)
      end
    end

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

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

    # Escreve esta resposta pendente agora: chama o modelo com streaming e manda o texto parcial
    # para a tela (no máximo um a cada Assistant.stream_interval segundos), grava a resposta com
    # as fontes, manda a versão final e publica assistant.answer_generated.
    # Idempotente: uma mensagem que não está pendente não é respondida de novo (devolve nil).
    def answer_now(question)
      return unless pending?

      answer =
        begin
          generate_answer(question).tap { |generated| finish_with!(generated) }
        rescue StandardError => error
          # Erro inesperado: o aluno vê o aviso em vez de "pensando…" para sempre, e o erro sobe
          # (aparece no log e no Solid Queue).
          give_up(error)
          raise
        end

      broadcast_replace
      publish_answer_generated(answer)
      answer
    end

    # Enfileira a geração da resposta (fila "assistant").
    def answer_later(question)
      GenerateAnswerJob.perform_later(id, question)
    end

    # Manda a mensagem, já desenhada, para quem está com a conversa aberta
    # (Turbo Streams por Action Cable; a tela assina o canal Conversation#stream_name).
    def broadcast_replace
      broadcast_replace_to conversation.stream_name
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

    private
      def generate_answer(question)
        lesson = Assistant.lesson_info(conversation.lesson_id)
        return Answer.failed unless lesson # a aula saiu do catálogo enquanto a pergunta esperava

        text = +""
        last_broadcast = nil

        Answer.for(question:, lesson:) do |piece|
          text << piece
          update!(status: :streaming) if pending?

          # Não manda um pacote por pedaço: no máximo um a cada stream_interval segundos.
          now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          next if last_broadcast && now - last_broadcast < Assistant.stream_interval

          last_broadcast = now
          self.content = text # só em memória: o texto final é gravado no fim
          broadcast_replace
        end
      end

      def give_up(error)
        Rails.logger.error("module=assistant answer=crashed message_id=#{id} error=#{error.class}: #{error.message.to_s.lines.first&.strip}")
        update!(content: Answer::FAILED_TEXT, status: :failed)
        broadcast_replace
      end

      # latency_ms: do clique até a resposta pronta, contando a espera na fila.
      def publish_answer_generated(answer)
        Shared::EventBus.publish(
          "assistant.answer_generated",
          message_id: id, conversation_id:, lesson_id: conversation.lesson_id, student_id: conversation.student_id,
          status: answer.status.to_s, latency_ms: ((Time.current - created_at) * 1000).round, has_sources: answer.sources.any?
        )
      end
  end
end

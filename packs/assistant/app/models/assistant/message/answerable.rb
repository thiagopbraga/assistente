module Assistant
  class Message
    # A geração da resposta do assistente: a resposta nasce pendente, apontando para a pergunta,
    # e é escrita fora da requisição (answer_later -> GenerateAnswerJob -> answer_now), com o
    # texto chegando à tela aos poucos (streaming por Turbo Streams).
    module Answerable
      extend ActiveSupport::Concern

      included do
        belongs_to :question, class_name: "Message", optional: true
      end

      # A resposta ainda está sendo preparada?
      def generating?
        pending? || streaming?
      end

      # Passou do tempo e nada chegou (o worker caiu, por exemplo)? A tela avisa em vez de "pensar" para sempre.
      def expired?
        generating? && created_at < Assistant.answer_timeout.seconds.ago
      end

      # Enfileira a geração da resposta (fila "assistant"). Só o id vai para a fila: o texto
      # da pergunta fica no banco.
      def answer_later
        GenerateAnswerJob.perform_later(id)
      end

      # Escreve esta resposta pendente agora: chama o modelo com streaming e manda o texto parcial
      # para a tela (no máximo um a cada Assistant.stream_interval segundos), grava a resposta com
      # as fontes, manda a versão final e publica assistant.answer_generated.
      # Idempotente: só quem consegue tirar a resposta de pending trabalha nela (devolve nil se
      # já foi respondida ou se outro job já está escrevendo).
      def answer_now
        return unless claim

        answer =
          begin
            generate_answer.tap { |generated| finish_with!(generated) }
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

      # Grava a resposta pronta (Assistant::Answer) e as fontes citadas, juntas.
      def finish_with!(answer)
        transaction do
          update!(content: answer.text, status: answer.status)
          cite(answer.sources)
        end
      end

      # Manda a mensagem, já desenhada, para quem está com a conversa aberta
      # (Turbo Streams por Action Cable; a tela assina o canal Conversation#stream_name).
      def broadcast_replace
        broadcast_replace_to conversation.stream_name
      end

      private
        # Tira a resposta de pending num único UPDATE: dois jobs para a mesma resposta (um retry
        # manual, por exemplo) não chamam o modelo duas vezes.
        def claim
          claimed = self.class.where(id:, status: :pending).update_all(status: :streaming, updated_at: Time.current) == 1
          reload if claimed
          claimed
        end

        def generate_answer
          lesson = Assistant.lesson_info(conversation.lesson_id)
          # A aula saiu do catálogo enquanto a pergunta esperava (ou a resposta não sabe a pergunta).
          return Answer.failed unless lesson && question

          text = +""
          last_broadcast = nil

          Answer.for(question: question.content, lesson:) do |piece|
            text << piece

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
end

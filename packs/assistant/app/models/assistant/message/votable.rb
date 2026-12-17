module Assistant
  class Message
    # O voto do aluno na resposta: "útil" ou "não útil". O aluno pode mudar de ideia (o último
    # voto vale) e cada voto é publicado como assistant.feedback_given para o analytics.
    module Votable
      extend ActiveSupport::Concern

      included do
        has_one :feedback, dependent: :destroy
      end

      # Só respostas prontas recebem voto (não a pergunta, nem uma resposta ainda sendo escrita).
      def votable?
        assistant? && (answered? || not_found?)
      end

      # Grava o voto e publica o evento. Devolve false se o voto for inválido (sem útil/não útil).
      def rate(helpful:)
        vote = feedback || build_feedback
        return false unless vote.update(helpful:)

        Shared::EventBus.publish(
          "assistant.feedback_given",
          message_id: id, lesson_id: conversation.lesson_id, student_id: conversation.student_id, helpful: vote.helpful
        )
        true
      end
    end
  end
end

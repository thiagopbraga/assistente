module Assistant
  class ApplicationController < ActionController::Base
    include Shared::StudentIdentity

    # Usa o layout do app (a "casca" da página: menu, rodapé).
    layout "application"

    private
      # A aula vem pela porta Assistant.lesson_info, nunca de um model de outro módulo.
      def load_lesson
        @lesson = Assistant.lesson_info(params[:lesson_id])
        head :not_found unless @lesson
      end

      # Cada aluno só enxerga a própria conversa: ela é buscada pelo student_id do cookie.
      def load_conversation
        load_lesson
        return if performed?

        @conversation = Conversation.for(student_id: current_student_id, lesson_id: @lesson.id)
      end
  end
end

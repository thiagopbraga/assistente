module Assistant
  class FeedbacksController < ApplicationController
    before_action :load_lesson, :load_conversation

    def create
      # Só respostas da própria conversa: a de outro aluno nem é encontrada (404).
      message = @conversation.messages.assistant.find(params[:message_id])

      if message.votable? && message.rate(helpful: params.expect(:helpful))
        respond_to do |format|
          format.turbo_stream { render turbo_stream: turbo_stream.replace(message, partial: "assistant/messages/message", locals: { message: }) }
          format.html { redirect_to lesson_conversation_path(@lesson.id) }
        end
      else
        head :unprocessable_entity
      end
    end
  end
end

module Assistant
  class FeedbacksController < ApplicationController
    before_action :load_lesson, :load_conversation

    def create
      message = GiveFeedback.new(conversation: @conversation, message_id: params[:message_id], helpful: params[:helpful]).call

      respond_to do |format|
        format.turbo_stream { render turbo_stream: turbo_stream.replace(message, partial: "assistant/messages/message", locals: { message: message }) }
        format.html { redirect_to lesson_conversation_path(@lesson.id) }
      end
    rescue ActiveRecord::RecordNotFound
      head :not_found
    rescue GiveFeedback::NotAllowed
      head :unprocessable_entity
    end
  end
end

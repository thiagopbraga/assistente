module Assistant
  class MessagesController < ApplicationController
    before_action :load_lesson, :load_conversation

    def create
      result = AskQuestion.new(conversation: @conversation, content: message_params[:content], lesson: @lesson).call

      if result.success?
        @user_message = result.user_message
        @assistant_message = result.assistant_message

        respond_to do |format|
          format.turbo_stream
          format.html { redirect_to lesson_conversation_path(@lesson.id) }
        end
      else
        # 422: o Turbo troca só o frame do formulário, mostrando o erro.
        @message = result.user_message
        render :new, status: :unprocessable_entity
      end
    end

    private
      def load_conversation
        @conversation = Conversation.for(**conversation_scope)
      end

      def message_params
        params.expect(message: [ :content ])
      end
  end
end

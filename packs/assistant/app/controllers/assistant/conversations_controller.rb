module Assistant
  class ConversationsController < ApplicationController
    before_action :load_lesson

    # Só abrir a página não grava nada: a conversa nasce na primeira pergunta.
    def show
      @conversation = Conversation.find_or_initialize_by(conversation_scope)
      @messages = @conversation.messages.includes(:sources, :feedback)
    end
  end
end

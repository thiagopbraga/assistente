module Assistant
  class ConversationsController < ApplicationController
    before_action :load_conversation

    def show
      @messages = @conversation.messages
    end
  end
end

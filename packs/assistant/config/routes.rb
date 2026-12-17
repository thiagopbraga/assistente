Assistant::Engine.routes.draw do
  # Uma conversa por aluno e por aula: /assistant/lessons/:lesson_id/conversation
  resources :lessons, only: [] do
    resource :conversation, only: :show do
      resources :messages, only: :create do
        # O voto "útil / não útil": POST .../messages/:message_id/feedback
        resource :feedback, only: :create
      end
    end
  end
end

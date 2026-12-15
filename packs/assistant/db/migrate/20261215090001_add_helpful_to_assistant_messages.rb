class AddHelpfulToAssistantMessages < ActiveRecord::Migration[8.1]
  def change
    # O voto do aluno na resposta: true (útil), false (não útil) ou nil (ainda não votou).
    add_column :assistant_messages, :helpful, :boolean
  end
end

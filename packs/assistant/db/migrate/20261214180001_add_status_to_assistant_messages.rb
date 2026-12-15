class AddStatusToAssistantMessages < ActiveRecord::Migration[8.1]
  def change
    # O status descreve o ciclo da RESPOSTA do assistente: pending (na fila), streaming (o modelo
    # está escrevendo), answered, not_found ou failed. A pergunta do aluno não tem status (nulo).
    add_column :assistant_messages, :status, :string

    # As respostas que já existem estão prontas.
    up_only { execute "UPDATE assistant_messages SET status = 'answered' WHERE role = 'assistant'" }

    add_check_constraint :assistant_messages, "status IN ('pending', 'streaming', 'answered', 'not_found', 'failed')",
                         name: "assistant_messages_status_known"
    add_check_constraint :assistant_messages, "(role = 'user') = (status IS NULL)", name: "assistant_messages_status_only_for_answers"

    # A resposta aponta para a pergunta que ela responde (o job recebe só o id da resposta).
    add_reference :assistant_messages, :question, foreign_key: { to_table: :assistant_messages, on_delete: :nullify }
  end
end

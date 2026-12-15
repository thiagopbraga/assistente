class AddStatusToAssistantMessages < ActiveRecord::Migration[8.1]
  def change
    # pending (na fila), streaming (o modelo está escrevendo), answered, not_found ou failed.
    # As mensagens que já existem (e as do aluno) ficam como "answered": já estão prontas.
    add_column :assistant_messages, :status, :string, null: false, default: "answered"
    add_check_constraint :assistant_messages, "status IN ('pending', 'streaming', 'answered', 'not_found', 'failed')",
                         name: "assistant_messages_status_known"
  end
end

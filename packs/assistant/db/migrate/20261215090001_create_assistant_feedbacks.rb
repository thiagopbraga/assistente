class CreateAssistantFeedbacks < ActiveRecord::Migration[8.1]
  def change
    # O voto do aluno numa resposta: um por resposta (o aluno pode mudar de ideia, e o voto
    # é atualizado). Sem registro = ainda não votou.
    create_table :assistant_feedbacks do |t|
      t.references :message, null: false, foreign_key: { to_table: :assistant_messages, on_delete: :cascade },
                             index: { unique: true }
      t.boolean :helpful, null: false

      t.timestamps
    end
  end
end

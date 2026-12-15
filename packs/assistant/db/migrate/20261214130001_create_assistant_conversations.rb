class CreateAssistantConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :assistant_conversations do |t|
      # lesson_id e student_id são valores comuns: não existe tabela de aulas
      # nem de alunos neste módulo, e não há chave estrangeira para outro módulo.
      t.bigint :lesson_id, null: false
      t.string :student_id, null: false
      t.timestamps
    end

    add_index :assistant_conversations, %i[student_id lesson_id], unique: true
  end
end

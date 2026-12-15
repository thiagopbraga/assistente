class CreateAssistantMessageSources < ActiveRecord::Migration[8.1]
  def change
    create_table :assistant_message_sources do |t|
      t.references :message, null: false, foreign_key: { to_table: :assistant_messages }
      t.integer :position, null: false

      # Cópia do que foi citado. Fica guardada aqui, e não por referência ao chunk:
      # se a aula for reprocessada, a citação antiga continua mostrando o que foi usado.
      t.bigint :lesson_id, null: false
      t.string :lesson_title, null: false
      t.integer :start_seconds
      t.text :content, null: false

      t.timestamps
    end

    add_index :assistant_message_sources, %i[message_id position], unique: true
  end
end

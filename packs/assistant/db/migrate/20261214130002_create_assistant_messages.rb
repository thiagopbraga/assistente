class CreateAssistantMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :assistant_messages do |t|
      t.references :conversation, null: false, foreign_key: { to_table: :assistant_conversations }
      t.string :role, null: false
      t.text :content, null: false
      t.timestamps

      t.check_constraint "role IN ('user', 'assistant')", name: "assistant_messages_role_known"
    end
  end
end

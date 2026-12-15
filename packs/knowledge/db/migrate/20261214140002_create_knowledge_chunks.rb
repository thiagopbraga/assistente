class CreateKnowledgeChunks < ActiveRecord::Migration[8.1]
  def change
    create_table :knowledge_chunks do |t|
      t.references :document, null: false, foreign_key: { to_table: :knowledge_documents }
      t.integer :position, null: false
      t.text :content, null: false
      t.integer :start_seconds
      t.integer :token_count, null: false
      t.timestamps

      t.check_constraint "position >= 0", name: "knowledge_chunks_position_not_negative"
      t.check_constraint "token_count > 0", name: "knowledge_chunks_token_count_positive"
      t.check_constraint "start_seconds >= 0", name: "knowledge_chunks_start_seconds_not_negative"
    end

    add_index :knowledge_chunks, %i[document_id position], unique: true
  end
end

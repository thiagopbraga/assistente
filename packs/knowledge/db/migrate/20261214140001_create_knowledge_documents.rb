class CreateKnowledgeDocuments < ActiveRecord::Migration[8.1]
  def change
    create_table :knowledge_documents do |t|
      # lesson_id e course_id são números comuns: não há FK para outro módulo.
      t.bigint :lesson_id, null: false
      t.bigint :course_id, null: false
      t.string :title, null: false
      t.text :content, null: false
      t.string :content_hash, null: false
      t.timestamps
    end

    add_index :knowledge_documents, :lesson_id, unique: true
    add_index :knowledge_documents, :course_id
  end
end

class AddFullTextSearchToKnowledgeChunks < ActiveRecord::Migration[8.1]
  def change
    # Coluna gerada pelo próprio Postgres: o texto do chunk "picado" em palavras-raiz (português).
    add_column :knowledge_chunks, :content_tsv, :virtual,
               type: :tsvector, as: "to_tsvector('portuguese', content)", stored: true

    add_index :knowledge_chunks, :content_tsv, using: :gin
  end
end

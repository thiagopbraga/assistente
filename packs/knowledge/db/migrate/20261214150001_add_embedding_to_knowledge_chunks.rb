class AddEmbeddingToKnowledgeChunks < ActiveRecord::Migration[8.1]
  def change
    # 768 é o tamanho dos vetores do nomic-embed-text (Knowledge::EMBEDDING_DIMENSIONS).
    # Se o modelo de embeddings mudar, esta coluna e todos os vetores precisam ser refeitos juntos.
    add_column :knowledge_chunks, :embedding, :vector, limit: 768

    # "Impressão digital" do que foi embutido (modelo + prefixo + texto):
    # se for a mesma, não precisamos gastar outra chamada ao modelo.
    add_column :knowledge_chunks, :embedding_fingerprint, :string

    # Índice HNSW com distância de cosseno: deixa a busca por vizinhos mais próximos rápida.
    add_index :knowledge_chunks, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end
end

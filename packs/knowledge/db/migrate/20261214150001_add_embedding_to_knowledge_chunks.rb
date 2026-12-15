class AddEmbeddingToKnowledgeChunks < ActiveRecord::Migration[8.1]
  def change
    # 768 é o tamanho dos vetores do nomic-embed-text (Knowledge::EMBEDDING_DIMENSIONS).
    # Se o modelo de embeddings mudar, esta coluna e todos os vetores precisam ser refeitos juntos.
    add_column :knowledge_chunks, :embedding, :vector, limit: 768

    # "Impressão digital" do que foi embutido (modelo + prefixo + texto):
    # se for a mesma, não precisamos gastar outra chamada ao modelo.
    add_column :knowledge_chunks, :embedding_fingerprint, :string

    # Vetor e impressão digital andam juntos: um nunca existe sem o outro.
    add_check_constraint :knowledge_chunks, "(embedding IS NULL) = (embedding_fingerprint IS NULL)",
                         name: "knowledge_chunks_embedding_with_fingerprint"

    # Índice HNSW com distância de cosseno: deixa a busca por vizinhos mais próximos rápida.
    add_index :knowledge_chunks, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end
end

namespace :knowledge do
  namespace :ingest do
    desc "Enfileira a ingestão de todas as aulas (um worker precisa estar rodando: bin/jobs)"
    task all: :environment do
      ids = Catalog.lesson_ids
      ids.each { |id| Knowledge::Document.ingest_later(id) }
      puts "#{ids.size} aulas enfileiradas na fila knowledge_ingestion."
    end

    desc "Ingere todas as aulas agora, sem fila (útil para testar no desenvolvimento)"
    task now: :environment do
      Catalog.lesson_ids.each do |id|
        result = Knowledge::Document.ingest_now(id)
        puts "aula #{id}: #{result.status} (#{result.chunks} chunks)"
      end
    end
  end

  namespace :embed do
    desc "Enfileira o embedding dos chunks que não têm vetor (ou cujo vetor ficou velho)"
    task all: :environment do
      pending = Knowledge::Chunk.pending_embedding
      pending.each(&:embed_later)
      puts "#{pending.size} chunks enfileirados na fila knowledge_ingestion."
    end

    desc "Gera agora, sem fila, os embeddings que faltam (precisa do Ollama no ar)"
    task now: :environment do
      generated = Knowledge::Chunk.pending_embedding.count { |chunk| Knowledge::Chunk.find(chunk.id).embed_now }
      puts "#{generated} embeddings gerados."
    end
  end

  desc "Mostra quantos documentos, chunks e embeddings existem"
  task stats: :environment do
    stats = Knowledge.stats
    puts "documentos: #{stats[:documents]}, chunks: #{stats[:chunks]}, com embedding em dia: #{stats[:embedded]}"
  end
end

namespace :knowledge do
  namespace :ingest do
    desc "Enfileira a ingestão de todas as aulas (um worker precisa estar rodando: bin/jobs)"
    task all: :environment do
      ids = Catalog.lesson_ids
      ids.each { |id| Knowledge::Ingestion::IngestLessonJob.perform_later(id) }
      puts "#{ids.size} aulas enfileiradas na fila knowledge_ingestion."
    end

    desc "Ingere todas as aulas agora, sem fila (útil para testar no desenvolvimento)"
    task now: :environment do
      Catalog.lesson_ids.each do |id|
        result = Knowledge::Ingestion::IngestLesson.new(lesson_id: id).call
        puts "aula #{id}: #{result.status} (#{result.chunks} chunks)"
      end
    end
  end

  desc "Mostra quantos documentos e chunks existem"
  task stats: :environment do
    stats = Knowledge.stats
    puts "documentos: #{stats[:documents]}, chunks: #{stats[:chunks]}"
  end
end

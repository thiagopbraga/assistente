require "test_helper"
require "minitest/mock"

# De ponta a ponta: a aula do catálogo vira documento, chunks e vetores (com o modelo de embeddings falso).
class EmbeddingWiringTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @course = Catalog::Course.create!(title: "Curso de vetores")
    @lesson = @course.lessons.create!(title: "Aula de vetores", position: 1, transcript: "[00:05] Primeira fala.\n[00:40] Segunda fala.")
    clear_enqueued_jobs
  end

  test "a aula do catálogo chega ao banco como chunks com embedding" do
    fake = ->(_text, kind: :document) { Array.new(Knowledge::EMBEDDING_DIMENSIONS) { |index| index.zero? ? 1.0 : 0.0 } }

    # Dentro do bloco, os jobs rodam na hora, inclusive os que outros jobs enfileiram.
    Knowledge::Embedder.stub(:embed, fake) do
      perform_enqueued_jobs { @lesson.update!(transcript: "[00:05] Primeira fala.\n[00:40] Segunda fala, revista.") }
    end

    document = Knowledge::Document.find_by!(lesson_id: @lesson.id)
    assert_predicate document.chunks, :any?
    assert document.chunks.all?(&:embedded?), "algum chunk da aula ficou sem vetor"
  end
end

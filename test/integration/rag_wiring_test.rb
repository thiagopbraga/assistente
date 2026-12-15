require "test_helper"
require "minitest/mock"

# O RAG inteiro, de ponta a ponta, com os modelos falsos:
# catálogo -> knowledge (busca) -> assistant (resposta com fontes) -> página do catálogo.
class RagWiringTest < ActionDispatch::IntegrationTest
  setup do
    @course = Catalog::Course.create!(title: "Curso de RAG")
    @routes_lesson = @course.lessons.create!(title: "Rotas e controllers", position: 1)
    @models_lesson = @course.lessons.create!(title: "Models", position: 2)
    @asking_lesson = @course.lessons.create!(title: "Aula atual", position: 3)

    add_chunk(@routes_lesson, "As rotas ligam uma URL a um controller", start_seconds: 82, embedding: unit(0))
    add_chunk(@models_lesson, "O model conversa com o banco de dados", start_seconds: 10, embedding: unit(1))
  end

  # Vetor de 768 posições com 1.0 na posição dada: vetores diferentes ficam bem distantes.
  def unit(index)
    Array.new(Knowledge::EMBEDDING_DIMENSIONS) { |position| position == index ? 1.0 : 0.0 }
  end

  def add_chunk(lesson, text, start_seconds:, embedding:)
    document = Knowledge::Document.create!(lesson_id: lesson.id, course_id: @course.id, title: lesson.title, content: text, content_hash: "h#{lesson.id}")
    document.chunks.create!(position: 0, content: text, token_count: 8, start_seconds: start_seconds,
                            embedding: embedding, embedding_fingerprint: Knowledge::Chunk.fingerprint_for(text))
  end

  def ask(question, question_vector:, reply:)
    sent_prompts = []
    fake_embed = ->(_text, kind: :document) { question_vector }
    fake_chat = lambda do |prompt, **_options|
      sent_prompts << prompt
      reply
    end

    Knowledge::Embedder.stub(:embed, fake_embed) do
      Assistant::LlmGateway.stub(:ask, fake_chat) do
        perform_enqueued_jobs(only: Assistant::GenerateAnswerJob) do
          post "/assistant/lessons/#{@asking_lesson.id}/conversation/messages", params: { message: { content: question } }
        end
      end
    end
    sent_prompts
  end

  test "a pergunta acha o trecho certo e a resposta cita a aula, com link para a página dela" do
    prompts = ask("Como as rotas funcionam?", question_vector: unit(0), reply: "As rotas ligam URL a controller [1].")

    assert_includes prompts.first, "[1] (Rotas e controllers, 01:22) As rotas ligam uma URL a um controller"
    assert_not_includes prompts.first, "banco de dados" # o outro trecho está longe demais

    follow_redirect!
    assert_select "#messages div.bg-slate-100", /As rotas ligam URL a controller/
    assert_select "#messages a[href='/catalog/courses/#{@course.id}/lessons/#{@routes_lesson.id}']", "Rotas e controllers · 01:22"
  end

  test "pergunta sem trecho parecido responde 'não encontrei' sem chamar o modelo de chat" do
    prompts = ask("Quem descobriu o Brasil?", question_vector: unit(5), reply: "não devia ser chamado")

    assert_empty prompts
    follow_redirect!
    assert_select "#messages div.bg-slate-100", /Não encontrei isso nas aulas/
  end

  test "com o modelo de embeddings fora do ar, o chat avisa em vez de quebrar" do
    down = ->(*, **) { raise Knowledge::Embedder::Unavailable, "Ollama fora do ar" }

    Knowledge::Embedder.stub(:embed, down) do
      perform_enqueued_jobs(only: Assistant::GenerateAnswerJob) do
        post "/assistant/lessons/#{@asking_lesson.id}/conversation/messages", params: { message: { content: "Oi?" } }
      end
    end

    follow_redirect!
    assert_response :success
    assert_select "#messages div.bg-slate-100", /Não consegui responder agora/
  end
end

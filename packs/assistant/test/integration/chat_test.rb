require "test_helper"
require "minitest/mock"

# Testa o chat só com o que o módulo conhece: a aula vem de uma porta falsa,
# sem nenhuma classe do catálogo.
class ChatTest < ActionDispatch::IntegrationTest
  setup do
    @original_lookup = Assistant.lesson_lookup
    @original_retrieval = Assistant.retrieval
    with_passages # por padrão a busca não acha nada (e nunca chama o Ollama)
    Assistant.lesson_lookup = lambda do |lesson_id|
      next unless lesson_id.to_s == "7"

      Assistant::LessonInfo.new(id: 7, course_id: 1, title: "Aula de teste", url: "/aula-de-teste")
    end
  end

  teardown do
    Assistant.lesson_lookup = @original_lookup
    Assistant.retrieval = @original_retrieval
  end

  # A busca falsa devolve sempre estas passagens (sem knowledge, sem Ollama).
  def with_passages(*passages)
    Assistant.retrieval = ->(query:, course_id:, lesson_id:, limit:) { passages }
  end

  def passage(lesson_id: 7, title: "Aula de teste", seconds: 125, content: "Trecho da aula")
    Assistant::Passage.new(lesson_id: lesson_id, lesson_title: title, start_seconds: seconds, content: content, score: 0.9)
  end

  test "a página do chat mostra o título da aula e o link de volta" do
    get "/assistant/lessons/7/conversation"

    assert_response :success
    assert_select "h1", /Aula de teste/
    assert_select "a[href='/aula-de-teste']", "← Voltar para a aula"
    assert_select "turbo-frame#new_message form"
    assert_select "turbo-cable-stream-source[channel='Turbo::StreamsChannel']" # a página assina o canal da conversa
  end

  test "só abrir o chat não grava uma conversa" do
    assert_no_difference -> { Assistant::Conversation.count } do
      get "/assistant/lessons/7/conversation"
    end
  end

  test "aula que não existe devolve 404" do
    get "/assistant/lessons/99/conversation"

    assert_response :not_found
  end

  test "perguntar devolve na hora um Turbo Stream com a pergunta, o 'Pensando…' e um formulário novo, e enfileira a resposta" do
    assert_enqueued_with(job: Assistant::GenerateAnswerJob, queue: "assistant") do
      post "/assistant/lessons/7/conversation/messages",
           params: { message: { content: "O que é um model?" } },
           as: :turbo_stream
    end

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select "turbo-stream[action='append'][target='messages']" do
      assert_select "template div.bg-indigo-600", /O que é um model\?/
      assert_select "template div.bg-slate-100", /Pensando…/
    end
    assert_select "turbo-stream[action='replace'][target='new_message']"
  end

  test "sem Turbo, perguntar redireciona de volta para o chat" do
    post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Oi" } }

    assert_redirected_to "/assistant/lessons/7/conversation"
    follow_redirect!
    assert_select "#messages div.bg-indigo-600", /Oi/
    assert_select "#messages div.bg-slate-100", /Pensando…/
  end

  test "pergunta em branco devolve 422 com o frame do formulário e o erro" do
    assert_no_difference -> { Assistant::Message.count } do
      post "/assistant/lessons/7/conversation/messages",
           params: { message: { content: "" } },
           headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
    end

    assert_response :unprocessable_entity
    assert_select "turbo-frame#new_message p.text-red-600", "Escreva uma pergunta antes de enviar."
  end

  test "a conversa é mantida entre visitas e é separada por aluno" do
    post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Pergunta do aluno A" } }
    get "/assistant/lessons/7/conversation"
    assert_select "#messages", /Pergunta do aluno A/

    reset! # novo navegador: novo cookie, outro aluno
    get "/assistant/lessons/7/conversation"
    assert_select "#messages", { text: /Pergunta do aluno A/, count: 0 }
  end

  test "a resposta cita as fontes, com link para a aula" do
    with_passages(passage)

    Assistant::LlmGateway.stub(:ask, ->(*, **) { "O Rails usa convenções [1]." }) do
      perform_enqueued_jobs { post "/assistant/lessons/7/conversation/messages", params: { message: { content: "O que é convenção?" } } }
    end
    follow_redirect!

    assert_select "#messages div.bg-slate-100", /O Rails usa convenções \[1\]\./
    assert_select "#messages a[href='/aula-de-teste']", "Aula de teste · 02:05"
  end

  test "sem fontes (não encontrei), a resposta não mostra a lista de fontes" do
    perform_enqueued_jobs { post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Pergunta sem resposta" } } }
    follow_redirect!

    assert_select "#messages div.bg-slate-100", /Não encontrei isso nas aulas/
    assert_select "#messages a", count: 0
  end

  test "se o modelo estiver fora do ar, o chat mostra um aviso amigável e continua funcionando" do
    with_passages(passage)
    failing = ->(*, **) { raise Assistant::LlmGateway::Unavailable, "timeout" }

    Assistant::LlmGateway.stub(:ask, failing) do
      perform_enqueued_jobs { post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Oi" } } }
    end

    assert_redirected_to "/assistant/lessons/7/conversation"
    follow_redirect!
    assert_response :success
    assert_select "#messages div.bg-slate-100", /Não consegui responder agora/
  end

  test "se a fonte citada sumiu do catálogo, mostra o rótulo sem link" do
    with_passages(passage(lesson_id: 99, title: "Aula apagada"))

    Assistant::LlmGateway.stub(:ask, ->(*, **) { "Resposta [1]." }) do
      perform_enqueued_jobs { post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Oi" } } }
    end
    follow_redirect!

    assert_select "#messages li", /Aula apagada · 02:05/
    assert_select "#messages li a", count: 0
  end

  test "uma resposta que ficou 'pensando' por tempo demais aparece como 'demorou demais'" do
    post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Oi" } }
    Assistant::Message.pending.update_all(created_at: (Assistant.answer_timeout + 1).seconds.ago)

    get "/assistant/lessons/7/conversation"

    assert_select "#messages div.bg-slate-100", /Demorou mais do que o esperado/
    assert_select "#messages", { text: /Pensando/, count: 0 }
  end

  test "o aluno vota na resposta e o voto aparece no lugar dos botões" do
    perform_enqueued_jobs { post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Pergunta" } } }
    answer = Assistant::Message.assistant.last
    follow_redirect!
    assert_select "#message_#{answer.id} form[action='/assistant/lessons/7/conversation/messages/#{answer.id}/feedback']", 2

    post "/assistant/lessons/7/conversation/messages/#{answer.id}/feedback", params: { helpful: true }, as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action='replace'][target='message_#{answer.id}']", /Você marcou como útil/
    assert_predicate answer.reload.feedback, :helpful?
  end

  test "votar numa resposta de outro aluno devolve 404" do
    other = Assistant::Conversation.for(student_id: "outro-aluno", lesson_id: 7)
    answer = other.messages.create!(role: :assistant, content: "Resposta", status: :answered)

    post "/assistant/lessons/7/conversation/messages/#{answer.id}/feedback", params: { helpful: true }

    assert_response :not_found
    assert_nil answer.reload.feedback
  end

  test "votar sem dizer se foi útil devolve 400 e não apaga o voto" do
    perform_enqueued_jobs { post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Pergunta" } } }
    answer = Assistant::Message.assistant.last
    answer.rate(helpful: true)

    post "/assistant/lessons/7/conversation/messages/#{answer.id}/feedback"

    assert_response :bad_request
    assert_predicate answer.reload.feedback, :helpful?
  end

  test "votar numa resposta que ainda está sendo gerada devolve 422" do
    post "/assistant/lessons/7/conversation/messages", params: { message: { content: "Pergunta" } }
    answer = Assistant::Message.assistant.last

    post "/assistant/lessons/7/conversation/messages/#{answer.id}/feedback", params: { helpful: true }

    assert_response :unprocessable_entity
    assert_nil answer.reload.feedback
  end
end

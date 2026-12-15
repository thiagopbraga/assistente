require "test_helper"
require "minitest/mock"
require "turbo/broadcastable/test_helper"

class GenerateAnswerJobTest < ActiveJob::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    @original_lookup = Assistant.lesson_lookup
    @original_retrieval = Assistant.retrieval
    @original_interval = Assistant.stream_interval
    Assistant.lesson_lookup = ->(id) { Assistant::LessonInfo.new(id: id.to_i, course_id: 1, title: "Aula", url: "/aula") }
    Assistant.retrieval = lambda do |query:, course_id:, lesson_id:, limit:|
      [ Assistant::Passage.new(lesson_id: 3, lesson_title: "Rotas", start_seconds: 75, content: "Trecho das rotas", score: 0.9) ]
    end
    Assistant.stream_interval = 0 # um broadcast por pedaço, para o teste conseguir contar

    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    @question = @conversation.messages.create!(role: :user, content: "Como funcionam as rotas?")
    @message = @conversation.messages.create!(role: :assistant, content: "", status: :pending, question: @question)
    @events = []
    @subscriber = Shared::EventBus.subscribe("assistant.answer_generated") { |payload| @events << payload }
  end

  teardown do
    Assistant.lesson_lookup = @original_lookup
    Assistant.retrieval = @original_retrieval
    Assistant.stream_interval = @original_interval
    Shared::EventBus.unsubscribe(@subscriber)
  end

  # Um modelo falso que escreve "Rotas ligam URL [1]." em 3 pedaços.
  def streaming_model
    lambda do |_prompt, **_options, &on_chunk|
      [ "Rotas ", "ligam URL ", "[1]." ].each { |piece| on_chunk.call(piece) }
      "Rotas ligam URL [1]."
    end
  end

  def run_job
    Assistant::LlmGateway.stub(:ask, streaming_model) do
      Assistant::GenerateAnswerJob.perform_now(@message.id)
    end
  end

  def captured_streams(&)
    capture_turbo_stream_broadcasts(@conversation.stream_name, &)
  end

  test "o job está na fila 'assistant'" do
    assert_equal "assistant", Assistant::GenerateAnswerJob.new.queue_name
  end

  test "grava a resposta e as fontes, e marca como respondida" do
    run_job

    @message.reload
    assert_predicate @message, :answered?
    assert_equal "Rotas ligam URL [1].", @message.content
    assert_equal [ "Rotas · 01:15" ], @message.sources.map(&:label)
  end

  test "manda o texto parcial e, no fim, a resposta completa com as fontes pela conversa" do
    streams = captured_streams { run_job }

    assert_equal %w[replace] * 4, streams.map { |stream| stream["action"] } # 3 pedaços + a versão final
    assert_equal "message_#{@message.id}", streams.first["target"]
    assert_match "Rotas", streams.first.to_html
    assert_match "escrevendo", streams.first.to_html # o cursor enquanto o modelo escreve
    assert_no_match(/Fontes/, streams.first.to_html) # as fontes só chegam no fim
    assert_match "Fontes", streams.last.to_html
    assert_match "Rotas · 01:15", streams.last.to_html
    assert_no_match(/escrevendo/, streams.last.to_html)
  end

  test "com intervalo, não manda um broadcast por pedaço" do
    Assistant.stream_interval = 60

    streams = captured_streams { run_job }

    assert_equal 2, streams.size # o primeiro pedaço e a versão final
  end

  test "publica assistant.answer_generated com o tempo e o resultado" do
    run_job

    assert_equal 1, @events.size
    event = @events.first
    assert_equal [ @message.id, @conversation.id, 10, "aluno-1", "answered", true ],
                 event.values_at(:message_id, :conversation_id, :lesson_id, :student_id, :status, :has_sources)
    assert_kind_of Integer, event[:latency_ms]
  end

  test "sem trechos: não chama o modelo, marca como não encontrada e publica o evento sem fontes" do
    Assistant.retrieval = ->(query:, course_id:, lesson_id:, limit:) { [] }

    Assistant::LlmGateway.stub(:ask, ->(*, **) { raise "não devia chamar" }) do
      Assistant::GenerateAnswerJob.perform_now(@message.id)
    end

    assert_predicate @message.reload, :not_found?
    assert_equal [ "not_found", false ], @events.first.values_at(:status, :has_sources)
  end

  test "se o modelo cair, o aluno recebe o aviso amigável (status failed)" do
    Assistant::LlmGateway.stub(:ask, ->(*, **) { raise Assistant::LlmGateway::Unavailable, "timeout" }) do
      Assistant::GenerateAnswerJob.perform_now(@message.id)
    end

    @message.reload
    assert_predicate @message, :failed?
    assert_equal Assistant::Answer::FAILED_TEXT, @message.content
  end

  test "se a aula saiu do catálogo enquanto a pergunta esperava, avisa sem chamar a busca" do
    Assistant.lesson_lookup = ->(_id) { nil }
    Assistant.retrieval = ->(**) { raise "não devia buscar" }

    Assistant::GenerateAnswerJob.perform_now(@message.id)

    assert_predicate @message.reload, :failed?
    assert_equal "failed", @events.first[:status]
  end

  test "um erro inesperado não deixa a tela 'pensando' para sempre: avisa o aluno e deixa o erro aparecer" do
    Assistant.retrieval = ->(query:, course_id:, lesson_id:, limit:) { raise "bug inesperado" }

    streams = captured_streams do
      assert_raises(RuntimeError) { Assistant::GenerateAnswerJob.perform_now(@message.id) }
    end

    assert_predicate @message.reload, :failed?
    assert_match "Não consegui responder agora", streams.last.to_html
  end

  test "é idempotente: uma mensagem que já foi respondida não é respondida de novo" do
    run_job
    @events.clear

    Assistant::LlmGateway.stub(:ask, ->(*, **) { raise "não devia chamar" }) do
      Assistant::GenerateAnswerJob.perform_now(@message.id)
    end

    assert_empty @events
    assert_equal "Rotas ligam URL [1].", @message.reload.content
  end

  test "se a mensagem sumiu antes de o job rodar, o job é descartado sem erro" do
    assert_nothing_raised { Assistant::GenerateAnswerJob.perform_now(0) }
  end

  test "dois jobs para a mesma resposta: só o que pegou a resposta primeiro chama o modelo" do
    other_copy = Assistant::Message.find(@message.id) # outro job, que leu a resposta ainda pendente
    run_job

    Assistant::LlmGateway.stub(:ask, ->(*, **) { raise "não devia chamar" }) do
      assert_nil other_copy.answer_now
    end
    assert_equal 1, @events.size
  end

  test "manda o texto do banco para o modelo (a pergunta não viaja pela fila)" do
    prompts = []
    Assistant::LlmGateway.stub(:ask, ->(prompt, **) { prompts << prompt; "ok [1]" }) do
      Assistant::GenerateAnswerJob.perform_now(@message.id)
    end

    assert_includes prompts.first, "Pergunta: Como funcionam as rotas?"
  end
end

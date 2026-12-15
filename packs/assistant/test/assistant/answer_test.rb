require "test_helper"

class AnswerTest < ActiveSupport::TestCase
  Lesson = Data.define(:id, :course_id, :title, :url)

  # Um "modelo de chat" falso: devolve o texto combinado e anota o que recebeu.
  class FakeGateway
    attr_reader :prompts, :instructions

    def initialize(reply)
      @reply = reply
      @prompts = []
    end

    def ask(prompt, instructions: nil, &on_chunk)
      @prompts << prompt
      @instructions = instructions
      raise @reply if @reply.is_a?(Exception)

      @reply.scan(/\S+\s*/).each { |piece| on_chunk.call(piece) } if on_chunk # streaming: palavra por palavra
      @reply
    end
  end

  setup do
    @lesson = Lesson.new(id: 7, course_id: 3, title: "Aula", url: "/aula")
    @passages = [
      Assistant::Passage.new(lesson_id: 1, lesson_title: "Rotas", start_seconds: 82, content: "As rotas ligam\nURL a controller", score: 0.8),
      Assistant::Passage.new(lesson_id: 2, lesson_title: "Models", start_seconds: nil, content: "O model fala com o banco", score: 0.7)
    ]
    @searches = []
    @retrieval = lambda do |query:, course_id:, lesson_id:, limit:|
      @searches << { query: query, course_id: course_id, lesson_id: lesson_id, limit: limit }
      @passages
    end
  end

  def build(reply, &on_text)
    @gateway = FakeGateway.new(reply)
    Assistant::Answer.for(question: "Como funcionam as rotas?", lesson: @lesson, retrieval: @retrieval, gateway: @gateway, &on_text)
  end

  test "busca no curso da aula, com o limite configurado" do
    build("Rotas ligam URL a controller [1].")

    assert_equal [ { query: "Como funcionam as rotas?", course_id: 3, lesson_id: nil, limit: Assistant.passages_limit } ], @searches
  end

  test "o prompt leva os trechos numerados, com aula e tempo, e a pergunta" do
    build("ok [1]")

    prompt = @gateway.prompts.first
    assert_includes prompt, "[1] (Rotas, 01:22) As rotas ligam URL a controller"
    assert_includes prompt, "[2] (Models) O model fala com o banco"
    assert_includes prompt, "Pergunta: Como funcionam as rotas?"
    assert_includes @gateway.instructions, "Não encontrei isso nas aulas."
  end

  test "responde e devolve só as fontes que o modelo citou" do
    answer = build("As rotas ligam a URL a um controller [1].")

    assert_equal :answered, answer.status
    assert_equal "As rotas ligam a URL a um controller [1].", answer.text
    assert_equal [ 1 ], answer.sources.map(&:lesson_id)
  end

  test "se o modelo não citou ninguém, mostra todos os trechos consultados" do
    answer = build("As rotas ligam a URL a um controller.")

    assert_equal [ 1, 2 ], answer.sources.map(&:lesson_id)
  end

  test "ignora citações de números que não existem" do
    answer = build("Veja [2] e também [9].")

    assert_equal [ 2 ], answer.sources.map(&:lesson_id)
  end

  test "sem trechos, nem chama o modelo" do
    @passages = []

    answer = build("não deveria ser usado")

    assert_equal :not_found, answer.status
    assert_equal Assistant::Answer::NOT_FOUND_TEXT, answer.text
    assert_empty @gateway.prompts
  end

  test "se o modelo diz que não encontrou, não mostra fontes" do
    answer = build("Não encontrei isso nas aulas.")

    assert_equal :not_found, answer.status
    assert_empty answer.sources
  end

  test "se a busca falhar, devolve o texto amigável sem chamar o modelo" do
    @retrieval = ->(**) { raise Assistant::RetrievalFailed, "embeddings fora do ar" }

    answer = build("não deveria ser usado")

    assert_equal :failed, answer.status
    assert_empty @gateway.prompts
  end

  test "se o modelo falhar, devolve um texto amigável (Fail Independence)" do
    answer = build(Assistant::LlmGateway::Unavailable.new("timeout"))

    assert_equal :failed, answer.status
    assert_equal Assistant::Answer::FAILED_TEXT, answer.text
    assert_empty answer.sources
  end

  test "entrega o texto pedaço por pedaço a quem pediu streaming" do
    pieces = []
    answer = build("Rotas ligam URL [1].") { |piece| pieces << piece }

    assert_equal [ "Rotas ", "ligam ", "URL ", "[1]." ], pieces
    assert_equal pieces.join, answer.text
  end
end

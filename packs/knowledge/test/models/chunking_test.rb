require "test_helper"

class ChunkingTest < ActiveSupport::TestCase
  TEXT = <<~TEXT
    [00:05] Primeira fala da aula, bem curta.
    [00:20] Segunda fala, um pouco maior que a primeira para ocupar espaço.
    [00:45] Terceira fala, também com um tamanho razoável para o teste.
    [01:10] Quarta fala, que fecha o assunto da aula.

    Material: Resumo
    Primeira linha do material.
    Segunda linha do mesmo parágrafo.

    Outro parágrafo do material.
  TEXT

  def chunking(**options)
    Knowledge::Chunking.new(**{ strategy: :window, max_tokens: 30, overlap: 1 }.merge(options))
  end

  test "a estratégia segment faz um chunk por segmento, com o tempo de início" do
    pieces = chunking(strategy: :segment).split(TEXT)

    assert_equal 6, pieces.size
    assert_equal [ 5, 20, 45, 70, nil, nil ], pieces.map(&:start_seconds)
    assert_equal "Primeira fala da aula, bem curta.", pieces.first.content
    assert_equal "Material: Resumo\nPrimeira linha do material.\nSegunda linha do mesmo parágrafo.", pieces[4].content
  end

  test "na estratégia window nenhum chunk passa do limite de tokens" do
    pieces = chunking.split(TEXT)

    assert_operator pieces.size, :>, 1
    assert pieces.all? { |piece| piece.token_count <= 30 }, "algum chunk passou de 30 tokens: #{pieces.map(&:token_count)}"
  end

  test "as posições começam em zero e seguem em ordem" do
    pieces = chunking.split(TEXT)

    assert_equal (0...pieces.size).to_a, pieces.map(&:position)
  end

  test "o chunk seguinte repete o último segmento do anterior (sobreposição)" do
    pieces = chunking(max_tokens: 60).split(TEXT)

    assert_equal 2, pieces.size
    pieces.each_cons(2) do |first, second|
      assert_includes first.content, second.content.lines.first.strip
    end
  end

  test "com overlap zero os chunks não se repetem" do
    pieces = chunking(overlap: 0).split(TEXT)
    all_text = pieces.map(&:content).join("\n")

    assert_equal 1, all_text.scan("Primeira fala da aula").size
    assert_equal 1, all_text.scan("Quarta fala").size
  end

  test "todo o texto aparece nos chunks, na mesma ordem" do
    pieces = chunking(overlap: 0).split(TEXT)
    joined = pieces.map(&:content).join("\n")

    positions = [ "Primeira fala", "Segunda fala", "Terceira fala", "Quarta fala", "Material: Resumo", "Outro parágrafo" ].map { |part| joined.index(part) }
    assert_equal positions.sort, positions
    assert positions.none?(&:nil?)
  end

  test "um segmento maior que o limite vira um chunk sozinho" do
    pieces = chunking(max_tokens: 5).split("[00:01] #{'palavra ' * 20}\n[00:02] curto")

    assert_equal 2, pieces.size
    assert_operator pieces.first.token_count, :>, 5
  end

  test "texto vazio não gera chunks" do
    assert_empty chunking.split("")
    assert_empty chunking.split("  \n\n ")
  end

  test "configuração inválida é recusada" do
    assert_raises(ArgumentError) { chunking(strategy: :magic) }
    assert_raises(ArgumentError) { chunking(max_tokens: 0) }
    assert_raises(ArgumentError) { chunking(overlap: -1) }
  end

  test "usa a configuração do módulo quando nada é informado" do
    chunking = Knowledge::Chunking.new

    assert_equal Knowledge.chunk_strategy, chunking.strategy
    assert_equal Knowledge.chunk_max_tokens, chunking.max_tokens
    assert_equal chunking.split(TEXT), Knowledge::Chunking.split(TEXT)
  end
end

require "test_helper"
require "minitest/mock"

class EmbedderTest < ActiveSupport::TestCase
  FakeResult = Struct.new(:vector)

  test "adiciona o prefixo de documento e devolve o vetor" do
    vector = Array.new(Knowledge::EMBEDDING_DIMENSIONS) { 0.1 }
    sent = nil
    fake_embed = lambda do |text, **options|
      sent = { text: text, options: options }
      FakeResult.new(vector)
    end

    RubyLLM.stub(:embed, fake_embed) do
      assert_equal vector, Knowledge::Embedder.embed("o que é um model?")
    end

    assert_equal "#{Knowledge.document_prefix}o que é um model?", sent[:text]
    assert_equal Knowledge.embedding_model, sent[:options][:model]
  end

  test "usa o prefixo de pergunta quando kind é query" do
    vector = Array.new(Knowledge::EMBEDDING_DIMENSIONS) { 0.1 }
    sent = nil
    fake_embed = lambda do |text, **_options|
      sent = text
      FakeResult.new(vector)
    end

    RubyLLM.stub(:embed, fake_embed) do
      Knowledge::Embedder.embed("o que é um model?", kind: :query)
    end

    assert_equal "#{Knowledge.query_prefix}o que é um model?", sent
  end

  test "levanta erro quando o modelo devolve vetor do tamanho errado" do
    fake_embed = ->(_text, **_options) { FakeResult.new([ 0.1, 0.2, 0.3 ]) }

    RubyLLM.stub(:embed, fake_embed) do
      assert_raises(Knowledge::Embedder::DimensionMismatch) { Knowledge::Embedder.embed("oi") }
    end
  end

  test "erros de conexão e de tempo viram Knowledge::Embedder::Unavailable" do
    RubyLLM.stub(:embed, ->(*, **) { raise Faraday::ConnectionFailed, "sem conexão" }) do
      assert_raises(Knowledge::Embedder::Unavailable) { Knowledge::Embedder.embed("oi") }
    end
  end
end

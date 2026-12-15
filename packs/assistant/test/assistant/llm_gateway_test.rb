require "test_helper"
require "minitest/mock"

class LlmGatewayTest < ActiveSupport::TestCase
  Reply = Struct.new(:content)

  class FakeChat
    attr_reader :instructions

    def initialize(pieces)
      @pieces = pieces
    end

    def with_instructions(text)
      @instructions = text
      self
    end

    def ask(_prompt, &block)
      @pieces.each { |piece| block.call(Reply.new(piece)) } if block
      Reply.new(@pieces.join)
    end
  end

  test "devolve o texto da resposta" do
    fake_chat = FakeChat.new([ "Olá, ", "mundo" ])

    RubyLLM.stub(:chat, ->(**_options) { fake_chat }) do
      assert_equal "Olá, mundo", Assistant::LlmGateway.ask("oi", instructions: "Seja breve")
    end

    assert_equal "Seja breve", fake_chat.instructions
  end

  test "entrega cada pedaço ao bloco quando há streaming" do
    fake_chat = FakeChat.new([ "Olá, ", "mundo" ])
    pieces = []

    RubyLLM.stub(:chat, ->(**_options) { fake_chat }) do
      Assistant::LlmGateway.ask("oi") { |piece| pieces << piece }
    end

    assert_equal [ "Olá, ", "mundo" ], pieces
  end

  test "erros de conexão e de tempo viram Assistant::LlmGateway::Unavailable" do
    [ Faraday::TimeoutError.new("demorou"), Faraday::ConnectionFailed.new("sem conexão") ].each do |error|
      RubyLLM.stub(:chat, ->(**_options) { raise error }) do
        raised = assert_raises(Assistant::LlmGateway::Unavailable) { Assistant::LlmGateway.ask("oi") }
        assert_includes raised.message, error.class.name
      end
    end
  end
end

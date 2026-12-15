require "test_helper"

# Teste de arquitetura: protege as fronteiras entre os módulos em packs/.
#
# Regras (whitepaper "Arquiteturas Modulares", Tech Leads Club):
# - Independence: um módulo de domínio não usa classes de outro módulo de domínio.
# - State Isolation: um módulo não referencia tabelas de outro módulo.
# - "Domínios só dependem de shared, nunca entre si": o shared também não
#   conhece nenhum domínio.
class BoundariesTest < ActiveSupport::TestCase
  DOMAINS = %w[catalog knowledge assistant analytics].freeze
  PACKS = (DOMAINS + %w[shared]).freeze
  PACKS_DIR = Rails.root.join("packs")

  # Devolve a lista de violações de um trecho de código que pertence ao módulo `pack`.
  def self.violations_in(pack:, source:, path: "(trecho)")
    violations = []

    source.each_line.with_index(1) do |line, number|
      code = line.sub(/(^|\s)#(?!\{).*/, "") # ignora comentários (mas não #{interpolação})

      (DOMAINS - [ pack ]).each do |other|
        if code.match?(/(?<![\w:])#{other.capitalize}(?!\w)/)
          violations << "#{path}:#{number}: '#{pack}' usa a constante #{other.capitalize}, do módulo '#{other}'"
        end

        if code.match?(/["':]#{other}_\w+/)
          violations << "#{path}:#{number}: '#{pack}' referencia uma tabela do módulo '#{other}'"
        end
      end
    end

    violations
  end

  test "nenhum módulo usa classes ou tabelas de outro módulo" do
    violations = PACKS.flat_map do |pack|
      Dir.glob(PACKS_DIR.join(pack, "**", "*.{rb,erb,yml,rake}")).flat_map do |file|
        relative = Pathname.new(file).relative_path_from(Rails.root).to_s
        self.class.violations_in(pack: pack, source: File.read(file), path: relative)
      end
    end

    assert_empty violations, "Fronteiras violadas:\n  #{violations.join("\n  ")}"
  end

  test "cada módulo tem seu ponto de entrada público" do
    PACKS.each do |pack|
      assert PACKS_DIR.join(pack, "lib", "#{pack}.rb").file?, "falta packs/#{pack}/lib/#{pack}.rb"
      assert PACKS_DIR.join(pack, "#{pack}.gemspec").file?, "falta packs/#{pack}/#{pack}.gemspec"
    end
  end

  test "models de um módulo ficam dentro do namespace do módulo" do
    DOMAINS.each do |pack|
      loose = Dir.glob(PACKS_DIR.join(pack, "app", "models", "*.rb"))
      assert_empty loose, "models soltos em packs/#{pack}/app/models (mova para app/models/#{pack}/)"
    end
  end

  test "o detector reconhece uso de constante de outro módulo" do
    found = self.class.violations_in(pack: "assistant", source: "lesson = Catalog::Lesson.find(1)")
    assert_equal 1, found.size
    assert_match "Catalog", found.first
  end

  test "o detector reconhece referência a tabela de outro módulo" do
    found = self.class.violations_in(pack: "knowledge", source: "t.references :catalog_lessons, foreign_key: true")
    assert_equal 1, found.size
    assert_match "catalog", found.first
  end

  test "o detector impede o shared de conhecer módulos de domínio" do
    found = self.class.violations_in(pack: "shared", source: "Assistant.chat_model")
    assert_equal 1, found.size
  end

  test "o detector aceita o uso do próprio módulo, comentários e nomes de evento" do
    source = <<~RUBY
      # Catalog::Lesson só aparece num comentário
      Assistant.chat_model
      Shared::EventBus.publish("catalog.lesson.completed", lesson_id: 1, student_id: "x")
    RUBY

    assert_empty self.class.violations_in(pack: "assistant", source: source)
  end
end

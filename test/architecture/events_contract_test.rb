require "test_helper"

# Revisão do contrato de eventos (packs/shared/lib/shared/events.rb), olhando o código:
# - todo evento publicado ou assinado está no contrato (um nome errado seria pego aqui, e não em produção);
# - todo evento do contrato é publicado por alguém (contrato morto confunde quem lê).
class EventsContractTest < ActiveSupport::TestCase
  SOURCES = Dir.glob(Rails.root.join("{packs,config,app,lib}/**/*.rb")).reject { |file| file.include?("/test/") }

  # O código do arquivo, sem as linhas de comentário (exemplos em comentários não contam).
  def self.code(file)
    File.read(file).gsub(/^\s*#.*$/, "")
  end

  def self.names_used_with(method)
    SOURCES.flat_map { |file| code(file).scan(/EventBus\.#{method}\(\s*"([\w.]+)"/).flatten }.uniq
  end

  test "todo evento publicado está no contrato" do
    unknown = self.class.names_used_with(:publish) - Shared::Events::SCHEMAS.keys

    assert_empty unknown, "eventos publicados fora do contrato: #{unknown.join(', ')}"
  end

  test "todo evento assinado está no contrato" do
    unknown = self.class.names_used_with(:subscribe) - Shared::Events::SCHEMAS.keys

    assert_empty unknown, "eventos assinados fora do contrato: #{unknown.join(', ')}"
  end

  # O analytics assina os eventos num laço (Analytics::Event::TRACKED), que o regex acima não enxerga.
  test "os eventos que o analytics acompanha estão no contrato" do
    unknown = Analytics::Event::TRACKED - Shared::Events::SCHEMAS.keys

    assert_empty unknown, "eventos acompanhados pelo analytics fora do contrato: #{unknown.join(', ')}"
  end

  test "todo evento do contrato é publicado por algum módulo" do
    published = self.class.names_used_with(:publish)
    dead = Shared::Events::SCHEMAS.keys - published

    assert_empty dead, "eventos no contrato que ninguém publica: #{dead.join(', ')}"
  end

  test "cada evento é publicado só pelo módulo dono (o prefixo do nome)" do
    wrong = SOURCES.filter_map do |file|
      owner = file[%r{/packs/(\w+)/}, 1]
      next unless owner

      self.class.code(file).scan(/EventBus\.publish\(\s*"([\w.]+)"/).flatten
          .reject { |name| name.start_with?("#{owner}.") }
          .map { |name| "#{Pathname(file).relative_path_from(Rails.root)} publica #{name}" }
    end.flatten

    assert_empty wrong
  end
end

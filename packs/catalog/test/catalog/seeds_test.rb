require "test_helper"

class CatalogSeedsTest < ActiveSupport::TestCase
  test "os seeds criam o curso fictício com aulas e transcrições com tempo" do
    Catalog::Engine.load_seed

    course = Catalog::Course.find_by!(title: "Rails do Zero")
    assert_equal 6, course.lessons.count
    course.lessons.each do |lesson|
      assert_operator lesson.transcript_lines.size, :>=, 6, "a aula #{lesson.position} tem poucas linhas com tempo"
    end
    assert_operator Catalog::Material.count, :>=, 4
  end

  test "rodar os seeds duas vezes não duplica nada" do
    Catalog::Engine.load_seed
    counts = [ Catalog::Course.count, Catalog::Lesson.count, Catalog::Material.count ]

    Catalog::Engine.load_seed

    assert_equal counts, [ Catalog::Course.count, Catalog::Lesson.count, Catalog::Material.count ]
  end
end

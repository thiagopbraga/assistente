require "test_helper"

class RetrievalEvalTest < ActiveSupport::TestCase
  Case = Analytics::RetrievalEval::Case

  def evaluate(answers, cases, k: 3)
    Analytics::RetrievalEval.new(search: ->(question) { answers.fetch(question) }, k: k).score(cases)
  end

  test "hit rate e MRR: 1º lugar vale 1, 2º vale 0,5, fora do top k vale 0" do
    cases = [ Case.new("a?", "Aula A"), Case.new("b?", "Aula B"), Case.new("c?", "Aula C") ]
    answers = { "a?" => [ "Aula A", "Aula X" ], "b?" => [ "Aula X", "Aula B" ], "c?" => [ "X", "Y", "Z", "Aula C" ] }

    result = evaluate(answers, cases)

    assert_equal [ 1, 2, nil ], result.outcomes.map(&:rank)
    assert_equal 0.667, result.hit_rate # 2 de 3
    assert_equal 0.5, result.mrr        # (1 + 0,5 + 0) / 3
  end

  test "perguntas fora do curso contam como falso positivo se a busca devolver algo" do
    cases = [ Case.new("bolo?", nil), Case.new("kubernetes?", nil), Case.new("a?", "Aula A") ]
    answers = { "bolo?" => [], "kubernetes?" => [ "Aula A" ], "a?" => [ "Aula A" ] }

    result = evaluate(answers, cases)

    assert_equal 0.5, result.false_positive_rate
    assert_equal 1.0, result.hit_rate # as fora do curso não entram no hit rate
  end

  test "o conjunto de ouro do projeto carrega e tem perguntas dos dois tipos" do
    cases = Analytics::RetrievalEval.load_cases(Rails.root.join("eval/retrieval_golden_set.yml"))

    assert_operator cases.count(&:expected), :>=, 10
    assert_operator cases.count { |test_case| test_case.expected.nil? }, :>=, 2
  end
end

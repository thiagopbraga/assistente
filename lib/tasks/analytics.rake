# Avaliação offline da busca. Fica no app (e não no módulo analytics) porque liga dois módulos:
# o analytics mede, o knowledge busca.
namespace :analytics do
  namespace :eval do
    golden_set = -> { Analytics::RetrievalEval.load_cases(Rails.root.join("eval/retrieval_golden_set.yml")) }

    # A busca real, devolvendo só os títulos das aulas, em ordem. A estratégia e o corte vão
    # na chamada: a configuração do Knowledge não muda.
    search_with = lambda do |strategy:, max_distance:|
      lambda do |question|
        Knowledge.search(query: question, limit: 8, strategy:, max_distance:).map(&:lesson_title).uniq
      end
    end

    desc "Mede a busca no conjunto de ouro. Opções: STRATEGY=vector|hybrid, MAX_DISTANCE=0.36, K=4, VERBOSE=1"
    task retrieval: :environment do
      strategy = ENV.fetch("STRATEGY", Knowledge.search_strategy.to_s).to_sym
      max_distance = ENV.fetch("MAX_DISTANCE", Knowledge.max_distance.to_s).to_f
      k = ENV.fetch("K", "4").to_i

      result = Analytics::RetrievalEval.new(search: search_with.call(strategy:, max_distance:), k:).score(golden_set.call)

      puts "busca=#{strategy} corte=#{max_distance} k=#{k}"
      puts "hit rate@#{k}: #{result.hit_rate}  MRR: #{result.mrr}  falsos positivos (fora do curso): #{result.false_positive_rate}"
      next unless ENV["VERBOSE"]

      result.outcomes.each do |outcome|
        mark = outcome.expected ? (outcome.rank ? "#{outcome.rank}º" : "ERROU") : (outcome.found.empty? ? "ok" : "ACHOU ALGO")
        puts "  #{mark.ljust(10)} #{outcome.question}  ->  #{outcome.found.first(2).join(' | ')}"
      end
    end

    desc "Compara estratégias de busca e cortes de distância no conjunto de ouro (K=4)"
    task compare: :environment do
      k = ENV.fetch("K", "4").to_i
      cases = golden_set.call

      puts "busca   corte  hit_rate@#{k}  MRR    falsos_positivos"
      Knowledge::SEARCH_STRATEGIES.product([ 0.30, 0.33, 0.36, 0.40 ]).each do |strategy, max_distance|
        result = Analytics::RetrievalEval.new(search: search_with.call(strategy:, max_distance:), k:).score(cases)
        puts format("%-7s %-6s %-12s %-6s %s", strategy, max_distance, result.hit_rate, result.mrr, result.false_positive_rate)
      end
    end
  end
end

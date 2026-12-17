require "test_helper"

class MetricsPageTest < ActionDispatch::IntegrationTest
  setup do
    @original_password = Analytics.metrics_password
    # Senha gerada na hora: nenhuma credencial fica escrita no código.
    Analytics.metrics_password = SecureRandom.hex
  end

  teardown { Analytics.metrics_password = @original_password }

  def get_metrics(password: Analytics.metrics_password)
    get "/analytics/metrics", headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(Analytics.metrics_user, password) }
  end

  test "sem a senha, a página pede login" do
    get "/analytics/metrics"
    assert_response :unauthorized

    get_metrics(password: SecureRandom.hex)
    assert_response :unauthorized
  end

  test "a página mostra as métricas, mesmo sem dados" do
    get_metrics

    assert_response :success
    assert_select "h1", "Métricas do assistente"
    assert_select "dt", "Perguntas"
    assert_select "dd", { text: "—", minimum: 1 }
  end

  test "com eventos, mostra os números" do
    Analytics::Event.create!(name: "assistant.answer_generated", lesson_id: 1, student_id: "a", message_id: 1, occurred_at: Time.current,
                             data: { status: "answered", latency_ms: 2500, has_sources: true })

    get_metrics

    assert_select "dd", "100,0%" # respondidas com fonte
    assert_select "dd", "2,5 s"  # p50
  end
end

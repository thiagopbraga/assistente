# Assistente de Aulas (RAG em Rails, monólito modular)

Um assistente que tira dúvidas de alunos **com base nas aulas de um curso** (transcrições e materiais), cita as fontes com link e tempo ("Rotas e controllers · 01:22"), responde "Não encontrei isso nas aulas." quando o curso não cobre o assunto, e mede a própria qualidade.

Feito como estudo de Ruby on Rails e de arquitetura modular, seguindo os 10 princípios do whitepaper público da Tech Leads Club, "[Arquiteturas Modulares](https://github.com/tech-leads-club/modular-architectures-principles)". **O curso de exemplo é fictício** (6 aulas curtas sobre Rails, escritas para este projeto). A IA roda **100% local** com o Ollama: sem API paga, sem dados saindo da máquina.

## O que dá para fazer

- Navegar por cursos e aulas e marcar aulas como concluídas.
- Em cada aula, **perguntar ao assistente**: a resposta chega **aos poucos** (streaming), com as **fontes** citadas e link para a aula.
- Votar **útil / não útil** em cada resposta.
- Ver as **métricas** em `/analytics/metrics` (com login HTTP Basic): % respondidas com fonte, % "não encontrei", falhas, tempo de resposta p50/p95, % úteis e conclusões de aula.
- Rodar a **avaliação offline da busca** (hit rate@k e MRR) com um conjunto de perguntas de referência.

## Stack

Ruby 3.4 · Rails 8.1 · PostgreSQL 17 + **pgvector** · Hotwire (Turbo Frames, Turbo Streams, Stimulus) · Tailwind · Solid Queue (jobs) · Solid Cable (WebSocket) · gem `ruby_llm` + **Ollama** (`qwen2.5:3b` para o chat, `nomic-embed-text` para os embeddings) · gem `neighbor` · Minitest.

## Como rodar

Pré-requisitos: Ruby 3.4, PostgreSQL 17 com a extensão pgvector e o Ollama com os dois modelos:

```bash
ollama pull qwen2.5:3b
ollama pull nomic-embed-text
```

Depois:

```bash
bundle install
bin/rails db:prepare            # cria os bancos (app, fila, cable) e carrega as aulas de exemplo
bin/rails ollama:check          # confere o Ollama e os modelos
bin/rails knowledge:ingest:now  # divide as aulas em trechos (chunks)
bin/rails knowledge:embed:now   # gera os embeddings dos trechos
bin/dev                         # web + css + jobs, em http://localhost:3000
```

Checagens:

```bash
bin/rails test test packs       # testes (não chamam o Ollama: os modelos são trocados por falsos)
bin/rubocop
bin/rails zeitwerk:check
bundle exec packwerk check       # fronteiras por análise estática (Packwerk, opcional)
bin/rails analytics:eval:retrieval VERBOSE=1   # avaliação da busca (precisa do Ollama)
```

Configuração por variáveis de ambiente (todas opcionais): `ASSISTANT_CHAT_MODEL`, `KNOWLEDGE_EMBEDDING_MODEL`, `KNOWLEDGE_MAX_DISTANCE` (corte da busca, padrão `0.36`), `KNOWLEDGE_SEARCH_STRATEGY` (`vector` ou `hybrid`), `ASSISTANT_PASSAGES_LIMIT`, `OLLAMA_API_BASE`, `OLLAMA_REQUEST_TIMEOUT`, `ANALYTICS_USER` e `ANALYTICS_PASSWORD` (login da página de métricas; sem `ANALYTICS_PASSWORD`, a senha é aleatória a cada boot).

## Arquitetura

Um **monólito modular**: um app Rails só, um deploy só, mas dividido em módulos (Rails engines em `packs/`) com fronteiras verificadas por teste.

As fronteiras têm duas checagens, de propósito: o `test/architecture/boundaries_test.rb` lê o código e pega também o uso da API pública de outro módulo (`Knowledge.search` dentro do `assistant`) e de tabelas alheias; o **Packwerk** (`package.yml` em cada pack, `bundle exec packwerk check`, roda no CI) pega o uso de classes internas pelo Zeitwerk (`Knowledge::Chunk` dentro do `assistant`), com mensagens mais claras, mas não vê as APIs em `lib/`. Uma não substitui a outra.

```mermaid
flowchart LR
  subgraph app["App (config/initializers): liga os módulos"]
    wiring["module_wiring.rb<br/>event_subscriptions.rb"]
  end
  catalog["catalog<br/>cursos, aulas, materiais, conclusões"]
  knowledge["knowledge<br/>chunks, embeddings, busca"]
  assistant["assistant<br/>conversas, respostas, fontes, votos"]
  analytics["analytics<br/>eventos, métricas, avaliação"]
  shared["shared<br/>EventBus, contrato de eventos, identidade do aluno"]

  catalog -- "catalog.lesson.content_changed" --> knowledge
  assistant -. "porta Assistant.retrieval" .-> knowledge
  assistant -. "porta Assistant.lesson_lookup" .-> catalog
  knowledge -. "porta Knowledge.content_source" .-> catalog
  catalog -- "lesson.completed" --> analytics
  assistant -- "question_asked, answer_generated, feedback_given" --> analytics
  catalog & knowledge & assistant & analytics --> shared
```

Setas cheias são **eventos** (assíncronos, por job na fila do módulo que reage). Setas tracejadas são **portas**: o módulo declara o que precisa (uma lambda com contrato `Data.define`), e o **app** liga a porta ao outro módulo. **Nenhum módulo de domínio conhece outro**; só o `shared`.

| Módulo | Dono de (tabelas) | API pública (`packs/<m>/lib/<m>.rb`) | Fila |
|---|---|---|---|
| `catalog` | `catalog_courses`, `catalog_lessons`, `catalog_materials`, `catalog_lesson_completions` | `Catalog.find_lesson`, `Catalog.lesson_content`, `Catalog.complete_lesson`, ponto de extensão `lesson_actions` | — |
| `knowledge` | `knowledge_documents`, `knowledge_chunks` (com `vector(768)`) | `Knowledge.search(strategy:, max_distance:)` → `[Passage]`, porta `content_source` | `knowledge_ingestion` |
| `assistant` | `assistant_conversations`, `assistant_messages`, `assistant_message_sources`, `assistant_feedbacks` | portas `lesson_lookup`, `retrieval` | `assistant` |
| `analytics` | `analytics_events` | — | `analytics` |
| `shared` | — | `Shared::EventBus`, `Shared::Events::SCHEMAS`, `Shared::StudentIdentity` | — |

### O fluxo de uma pergunta (RAG)

1. `AskQuestion` grava a pergunta e uma resposta `pending` ("Pensando…"), publica `assistant.question_asked` e enfileira o `GenerateAnswerJob` (que chama `Message#answer_now`). A requisição volta em milissegundos.
2. O job pede trechos pela porta `Assistant.retrieval`. O app a liga a `Knowledge.search`, que embute a pergunta (`nomic-embed-text`), busca os vizinhos mais próximos no pgvector (distância de cosseno) e corta os que passam de `KNOWLEDGE_MAX_DISTANCE`.
3. Sem trechos: "Não encontrei isso nas aulas.", **sem chamar o modelo**. Com trechos: o prompt os numera (`[1] (Aula, mm:ss) texto`) e manda o modelo responder só com eles, citando os números, ou dizer que não encontrou.
4. A resposta vai para a tela **em streaming** (Turbo Streams por Solid Cable); no fim, a versão final com as fontes citadas e o evento `assistant.answer_generated` (status, latência, se teve fonte).
5. Falhas (Ollama fora do ar, tempo limite, busca fora do ar) viram "Não consegui responder agora": o resto do app continua de pé.

## Os 10 princípios e onde estão no código

| Princípio | Decisão no código |
|---|---|
| **Well-Defined Boundaries** | Cada módulo é um engine em `packs/`, com uma API pública em `lib/<módulo>.rb`; o resto é interno. `test/architecture/boundaries_test.rb` falha se um módulo usar classes ou tabelas de outro. |
| **Composability** | O app compõe os módulos em `config/initializers/module_wiring.rb` (portas) e `event_subscriptions.rb` (eventos). O botão "Perguntar ao assistente" entra no catálogo pelo ponto de extensão `Catalog.lesson_actions`. |
| **Independence** | Os testes de cada módulo rodam com portas falsas (o chat é testado sem nenhuma classe do catálogo; a busca, sem Ollama). |
| **Individual Scale** | Filas separadas no Solid Queue: `knowledge_ingestion` (worker próprio, 1 thread), `assistant` e `analytics`. |
| **Explicit Communication** | Eventos com contrato único em `packs/shared/lib/shared/events.rb`, validado na publicação; `test/architecture/events_contract_test.rb` checa que todo evento usado está no contrato e é publicado só pelo módulo dono. Portas com contratos `Data.define` (`Passage`, `LessonInfo`, `LessonContent`). |
| **Replaceability** | IA atrás de portas (`Knowledge::Embedder`, `Assistant::LlmGateway`): trocar Ollama por outro provedor muda um arquivo. Duas estratégias de busca com o mesmo contrato (`Knowledge::Search`, `:vector` e `:hybrid`), escolhidas por variável de ambiente ou na chamada. |
| **Deployment Independence** | Um deploy só (é um monólito), mas cada módulo tem migrations, rotas, jobs, views e testes próprios; dá para extrair um engine para um serviço sem reescrever os outros, trocando a porta por uma chamada HTTP. |
| **State Isolation** | Cada tabela tem um dono (prefixo do módulo). O `knowledge` guarda uma **cópia** do texto das aulas; o `assistant` guarda uma **cópia** das fontes citadas; o `analytics` guarda uma **cópia** dos eventos. |
| **Observability** | Logs com `module=<nome>` e cada evento logado com o payload; `/analytics/metrics` (p50/p95, % com fonte, % úteis); avaliação offline com hit rate@k e MRR. |
| **Fail Independence** | Assinantes de eventos só enfileiram; erros de um assinante não derrubam quem publicou. Ollama fora do ar vira uma mensagem amigável; uma resposta travada aparece como "demorou demais". |

## Qualidade: o que foi medido

**Busca** (`bin/rails analytics:eval:compare`, 15 perguntas sobre o curso + 3 fora dele, k = 4; os números variam um pouco entre execuções porque os embeddings em CPU não são 100% determinísticos). Os números abaixo vêm da execução de referência do guia do projeto, com o mesmo curso e os mesmos modelos; reproduza com `bin/rails analytics:eval:compare`:

| Busca | Corte | Hit rate@4 | MRR | Falsos positivos (fora do curso) |
|---|---|---|---|---|
| vetores | 0.36 | 0.87 a 0.93 | 0.65 a 0.72 | 0.67 |
| híbrida (vetores + full-text, RRF) | 0.33 | 0.93 | 0.85 a 0.88 | 0.33 |

A busca híbrida ganhou em todas as rodadas; o erro que sobra ("Como funciona o roteador?", quando a aula fala em "rotas") é de vocabulário, e se resolve com conteúdo ou com um modelo de embeddings maior.

**Respostas:** com o `qwen2.5:3b` em CPU, de 2 a 7 s por resposta (a primeira, com o modelo frio, até ~12 s). O modelo pequeno às vezes começa a resposta com `[1]` ou responde "não encontrei" mesmo quando a busca achou a aula certa: **busca certa ≠ resposta certa**, e por isso a página de métricas mede as respostas e a avaliação offline mede a busca.

## Decisões e limites conhecidos

- **Monólito modular, não microsserviços:** um time pequeno, um banco, um deploy; as fronteiras ficam no código e nos testes, e a extração para um serviço continua possível.
- **Identidade do aluno por cookie** (`Shared::StudentIdentity`), sem login: suficiente para o MVP.
- **Eventos entregues "pelo menos uma vez":** um job repetido pode duplicar um evento no analytics. A correção é um id único por evento.
- **A página de métricas usa HTTP Basic com um usuário só** (`ANALYTICS_USER`/`ANALYTICS_PASSWORD`). Em produção, ficaria atrás de um login de admin de verdade.
- **Votos guardados no `assistant_feedbacks`, um por resposta:** o aluno pode mudar o voto, o analytics recebe um evento a cada voto e a métrica conta só o último de cada resposta.
- **Avaliação com 18 perguntas** é pequena: serve para ver tendência, não diferenças de 1 ou 2 pontos.

## Como evoluiria

- **Produção:** Kamal (já vem no Rails 8) com Postgres gerenciado com pgvector. O Ollama em CPU não aguenta muitos alunos ao mesmo tempo: em produção, o `LlmGateway` e o `Embedder` apontariam para um provedor com GPU, **sem mudar nenhum outro arquivo** (as portas existem para isso).
- **Escala:** a fila `assistant` ganha workers próprios (`JOB_CONCURRENCY`); se a ingestão crescer, o `knowledge` é o primeiro candidato a virar um serviço (ele já conversa por evento e por uma porta de busca).
- **Qualidade:** aumentar o conjunto de ouro para 50 a 100 perguntas, tiradas das perguntas reais com "não útil" e "não encontrei"; testar um modelo de embeddings maior e um *reranker*; medir também a resposta (um modelo avaliando se a resposta é fiel aos trechos).
- **Produto:** link da fonte abrindo o vídeo no tempo citado; resumo da aula; o assistente sugerir a próxima aula; login de verdade no lugar do cookie.
- **Eventos:** id único por evento (idempotência no analytics) e, se um dia houver serviços separados, trocar o `EventBus` em processo por uma fila de mensagens, mantendo o mesmo contrato.

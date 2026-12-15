# Curso fictício para o desenvolvimento e para os testes do assistente.
# Todo o conteúdo abaixo foi inventado para este projeto.

lessons_data = [
  {
    title: "O que é o Rails e como um app é organizado",
    transcript: <<~TEXT,
      [00:00] Olá! Nesta primeira aula vamos entender o que é o Rails e para que ele serve.
      [00:12] O Rails é um framework web escrito em Ruby. Ele traz as peças prontas para construir um site: rotas, controllers, models e views.
      [00:31] A ideia central é a convenção sobre configuração: se você segue os nomes esperados, quase não precisa configurar nada.
      [00:52] Quando você roda rails new, o Rails cria a pasta app, com subpastas chamadas models, views e controllers.
      [01:15] O padrão MVC separa responsabilidades: o model conversa com o banco de dados, a view mostra o HTML e o controller liga os dois.
      [01:40] Uma requisição chega ao roteador, que escolhe um controller e uma action. A action busca os dados e renderiza uma view.
      [02:05] Para subir o servidor em desenvolvimento usamos o comando bin/dev, que também compila o Tailwind.
      [02:28] Na próxima aula vamos ver rotas e controllers em detalhe.
    TEXT
    materials: [
      { title: "Mapa das pastas do app", kind: "text", body: "app/models: classes que representam os dados.\napp/views: templates HTML com ERB.\napp/controllers: recebem as requisições.\nconfig/routes.rb: lista as rotas.\ndb/migrate: histórico de mudanças do banco." }
    ]
  },
  {
    title: "Rotas e controllers",
    transcript: <<~TEXT,
      [00:00] Nesta aula vamos ver como o Rails decide qual código executar quando alguém acessa um endereço.
      [00:14] O arquivo config/routes.rb liga um endereço e um verbo HTTP a uma action de um controller.
      [00:33] A linha resources :posts cria de uma vez as sete rotas do CRUD: index, show, new, create, edit, update e destroy.
      [00:58] Dentro do controller, cada action é um método. Se ela não chamar render nem redirect_to, o Rails renderiza a view com o mesmo nome.
      [01:22] Os parâmetros da requisição ficam em params. Nunca confie neles direto: use params.expect para permitir só os campos esperados.
      [01:49] Rotas aninhadas, como resources :courses do resources :lessons end, geram endereços como /courses/1/lessons/2.
      [02:15] O comando bin/rails routes lista todas as rotas do app e é ótimo para tirar dúvidas.
    TEXT
    materials: [
      { title: "As sete rotas do resources", kind: "markdown", body: "# As sete rotas do `resources`\n\n- GET /posts: index\n- GET /posts/new: new\n- POST /posts: create\n- GET /posts/:id: show\n- GET /posts/:id/edit: edit\n- PATCH /posts/:id: update\n- DELETE /posts/:id: destroy" }
    ]
  },
  {
    title: "Models, migrations e o Active Record",
    transcript: <<~TEXT,
      [00:00] Agora vamos falar do banco de dados. No Rails, quem cuida dele é o Active Record.
      [00:15] Cada tabela é representada por uma classe model. A tabela posts, por exemplo, vira a classe Post.
      [00:36] Para mudar o banco usamos migrations: arquivos Ruby que descrevem a mudança e ficam guardados no histórico do projeto.
      [01:02] O comando bin/rails db:migrate aplica as migrations pendentes e atualiza o arquivo db/schema.rb.
      [01:28] Validações como validates :title, presence: true impedem que dados inválidos sejam salvos.
      [01:55] Associações como has_many e belongs_to ligam os models. A chave estrangeira fica na tabela do lado belongs_to.
      [02:24] Com o Active Record você consulta assim: Post.where(published: true).order(:created_at). Isso gera SQL por baixo dos panos.
      [02:50] Cuidado com o problema do N mais um: use includes para carregar as associações de uma vez.
    TEXT
    materials: [
      { title: "Exemplo de migration", kind: "text", body: "class CreatePosts < ActiveRecord::Migration[8.1]\n  def change\n    create_table :posts do |t|\n      t.string :title, null: false\n      t.text :body\n      t.timestamps\n    end\n  end\nend" },
      { title: "Perguntas para revisar", kind: "markdown", body: "1. Para que serve o db/schema.rb?\n2. Qual a diferença entre validar no model e ter `null: false` no banco?\n3. Quando usar `includes`?" }
    ]
  },
  {
    title: "Views, partials e helpers",
    transcript: <<~TEXT,
      [00:00] Vamos ver como o Rails monta o HTML que o usuário enxerga.
      [00:13] As views usam ERB, que mistura HTML com código Ruby. O sinal de igual dentro da tag imprime o resultado na página.
      [00:35] Um partial é um pedaço de view reutilizável. Seu arquivo começa com sublinhado, como _post.html.erb, e é usado com render.
      [01:01] O layout application.html.erb envolve todas as páginas. É nele que ficam o menu e o rodapé.
      [01:27] Helpers são métodos disponíveis nas views. link_to, form_with e image_tag são exemplos que já vêm no Rails.
      [01:54] Por segurança, o ERB escapa todo texto por padrão. Só use html_safe quando tiver certeza absoluta do conteúdo.
      [02:20] Com o Tailwind, estilizamos direto no HTML usando classes utilitárias, como text-lg e bg-white.
    TEXT
    materials: []
  },
  {
    title: "Hotwire: Turbo Frames e Turbo Streams",
    transcript: <<~TEXT,
      [00:00] O Hotwire permite criar páginas dinâmicas sem escrever muito JavaScript. Ele tem duas partes principais: Turbo e Stimulus.
      [00:20] O Turbo Drive intercepta cliques em links e envios de formulário e troca só o conteúdo do corpo da página, deixando a navegação rápida.
      [00:46] Um Turbo Frame é uma região da página, marcada com turbo-frame e um id. Links e formulários dentro dela só atualizam essa região.
      [01:15] Um Turbo Stream é uma resposta com instruções como append, prepend, replace e remove, cada uma apontando para um elemento pelo id.
      [01:44] Assim o servidor pode acrescentar uma mensagem nova numa lista sem recarregar a página.
      [02:10] Quando um formulário tem erro, devolva a página com o status 422, para o Turbo mostrar os erros no lugar do formulário.
      [02:36] Os Turbo Streams também podem ser enviados por WebSocket, para atualizar vários usuários ao mesmo tempo.
    TEXT
    materials: [
      { title: "Cola rápida do Turbo", kind: "markdown", body: "- **Turbo Drive**: navegação rápida, automática.\n- **Turbo Frame**: atualiza só uma região.\n- **Turbo Stream**: instruções `append`, `prepend`, `replace`, `remove`." }
    ]
  },
  {
    title: "Stimulus: um pouco de JavaScript",
    transcript: <<~TEXT,
      [00:00] O Stimulus é o outro lado do Hotwire: um jeito simples de adicionar comportamento ao HTML que o servidor já gerou.
      [00:19] Um controller Stimulus é uma classe JavaScript ligada a um elemento pelo atributo data-controller.
      [00:41] Targets são elementos importantes dentro do controller, marcados com data-nome-do-controller-target.
      [01:08] Actions ligam eventos do navegador a métodos do controller, como data-action igual a click->nome#metodo.
      [01:36] O Stimulus observa o HTML: se o Turbo troca um pedaço da página, os controllers novos são conectados sozinhos.
      [02:03] Use o Stimulus para pequenas coisas, como limpar um campo, rolar uma lista ou habilitar um botão. O resto o servidor resolve.
    TEXT
    materials: []
  }
].freeze

course = Catalog::Course.find_or_create_by!(title: "Rails do Zero") do |new_course|
  new_course.description = "Curso fictício de introdução ao Rails com Hotwire, usado para testar o assistente de aulas."
end

lessons_data.each_with_index do |data, index|
  lesson = course.lessons.find_or_initialize_by(position: index + 1)
  lesson.update!(title: data[:title], transcript: data[:transcript])

  data[:materials].each do |material|
    lesson.materials.find_or_create_by!(title: material[:title]) do |new_material|
      new_material.kind = material[:kind]
      new_material.body = material[:body]
    end
  end
end

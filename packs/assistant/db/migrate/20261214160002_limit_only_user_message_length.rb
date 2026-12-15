class LimitOnlyUserMessageLength < ActiveRecord::Migration[8.1]
  # O limite de 1000 caracteres é da pergunta do aluno. A resposta do modelo pode passar disso
  # (e não deve quebrar o chat ao ser gravada).
  def change
    remove_check_constraint :assistant_messages, "char_length(content) <= 1000", name: "assistant_messages_content_length"
    add_check_constraint :assistant_messages, "role <> 'user' OR char_length(content) <= 1000", name: "assistant_messages_content_length"
  end
end

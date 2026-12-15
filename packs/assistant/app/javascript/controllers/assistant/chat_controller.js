import { Controller } from "@hotwired/stimulus"

// Controller do chat: rola a conversa até o fim, desabilita o botão
// enquanto a pergunta vai e limpa o campo quando a resposta chega.
export default class extends Controller {
  static targets = ["messages", "input", "submit"]

  connect() {
    this.scrollToBottom()
    this.inputTarget.focus()
    // Sempre que uma mensagem é adicionada (pelo Turbo Stream), rola até o fim.
    this.observer = new MutationObserver(() => this.scrollToBottom())
    this.observer.observe(this.messagesTarget, { childList: true })
  }

  disconnect() {
    this.observer?.disconnect()
  }

  start() {
    this.submitTarget.disabled = true
    this.submitTarget.value = "Enviando…"
  }

  finish(event) {
    this.submitTarget.disabled = false
    this.submitTarget.value = "Perguntar"
    if (event.detail.success) this.inputTarget.value = ""
    this.inputTarget.focus()
  }

  scrollToBottom() {
    this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
  }
}

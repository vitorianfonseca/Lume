import Foundation
import Testing
@testable import Lume

@Suite("Acesso ao Claude: chave própria ou Lume Plus")
struct AcessoAoClaudeTests {
    private let servidor = URL(string: "https://lumi.exemplo.workers.dev")!

    @Test("A chave própria tem sempre prioridade, com ou sem Plus")
    func chaveProprio() {
        #expect(AcessoAoClaude.chave(guardada: "  sk-ant-1 ", servidor: servidor, plusAtivo: true) == "sk-ant-1")
        #expect(AcessoAoClaude.chave(guardada: "sk-ant-1", servidor: nil, plusAtivo: false) == "sk-ant-1")
    }

    @Test("Com Plus e servidor configurado, não é preciso chave")
    func plus() {
        #expect(AcessoAoClaude.chave(guardada: nil, servidor: servidor, plusAtivo: true) == AcessoAoClaude.marcaDoPlus)
        #expect(AcessoAoClaude.chave(guardada: "   ", servidor: servidor, plusAtivo: true) == AcessoAoClaude.marcaDoPlus)
    }

    @Test("Sem servidor ou sem Plus, e sem chave, o Claude não está disponível")
    func indisponivel() {
        #expect(AcessoAoClaude.chave(guardada: nil, servidor: nil, plusAtivo: true) == nil)
        #expect(AcessoAoClaude.chave(guardada: nil, servidor: servidor, plusAtivo: false) == nil)
    }

    @Test("A chave própria vai no x-api-key e o destino não muda")
    func autenticarComChave() async throws {
        var pedido = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        try await AcessoAoClaude.autenticar(&pedido, chave: "sk-ant-1", servidor: servidor)
        #expect(pedido.value(forHTTPHeaderField: "x-api-key") == "sk-ant-1")
        #expect(pedido.url?.host == "api.anthropic.com")
        #expect(pedido.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test("Via Plus sem assinatura verificada falha em vez de enviar o pedido")
    func plusSemAssinatura() async {
        var pedido = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        await #expect(throws: AcessoAoClaude.Erro.self) {
            try await AcessoAoClaude.autenticar(&pedido, chave: AcessoAoClaude.marcaDoPlus, servidor: nil)
        }
        #expect(pedido.value(forHTTPHeaderField: "x-api-key") == nil)
    }
}

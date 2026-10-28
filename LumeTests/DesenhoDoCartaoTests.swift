import Foundation
import Testing
@testable import Lume

@Suite("Design do cartão: escolhido na conta, com predefinição estável")
struct DesenhoDoCartaoTests {
    @Test("Contas antigas: a principal é ouro e as outras têm um desenho estável pelo nome")
    func predefinido() {
        #expect(DesenhoDoCartao.predefinido(nome: "Revolut", principal: true) == .dourado)
        let cgd = DesenhoDoCartao.predefinido(nome: "CGD", principal: false)
        #expect(cgd != .dourado)
        #expect(DesenhoDoCartao.predefinido(nome: "CGD", principal: false) == cgd)
    }

    @Test("Uma conta nova sugere o primeiro desenho que ninguém usa")
    func sugestao() {
        #expect(DesenhoDoCartao.sugestao(emUso: []) == .dourado)
        #expect(DesenhoDoCartao.sugestao(emUso: [.dourado, .platina]) == .titanioPreto)
        #expect(DesenhoDoCartao.sugestao(emUso: DesenhoDoCartao.allCases) == .platina)
    }

    @Test("O desenho escolhido fica na conta; sem escolha, vale a predefinição")
    func naConta() {
        let conta = Conta(nome: "CGD")
        #expect(conta.desenhoRaw.isEmpty)
        #expect(conta.desenho == .predefinido(nome: "CGD", principal: false))
        conta.desenho = .esmeralda
        #expect(conta.desenhoRaw == "esmeralda")
        #expect(conta.desenho == .esmeralda)
    }

    @Test("Todos os desenhos têm imagem nos Assets")
    func imagens() throws {
        let assets = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Lume/Assets.xcassets")
        for desenho in DesenhoDoCartao.allCases {
            #expect(FileManager.default.fileExists(atPath: assets.appending(path: "\(desenho.imagem).imageset").path()), "\(desenho)")
        }
    }
}

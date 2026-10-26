import Foundation
import Testing
@testable import Lume

@Suite("Explica-me isto: validação do que o modelo devolve")
struct ExplicadorDeDocumentosTests {
    private func gerada(resumo: String = "Uma carta das Finanças.", passos: [String] = ["Lê com calma"], valor: String = "") -> ExplicacaoGerada {
        ExplicacaoGerada(tipo: "Carta das Finanças", resumo: resumo, oQueFazer: passos, prazo: "", valor: valor)
    }

    @Test("Um resumo vazio não é explicação")
    func validarRejeitaResumoVazio() {
        #expect(ExplicadorDeDocumentos.validar(gerada(resumo: "   ")) == nil)
    }

    @Test("No máximo cinco passos")
    func validarCortaPassos() throws {
        let passos = (1...8).map { "Passo \($0)" }
        let explicacao = try #require(ExplicadorDeDocumentos.validar(gerada(passos: passos)))
        #expect(explicacao.oQueFazer == Array(passos.prefix(5)))
    }

    @Test("O valor lê-se em português, com espaço nos milhares e vírgula")
    func validarValor() throws {
        let explicacao = try #require(ExplicadorDeDocumentos.validar(gerada(valor: "1 234,50")))
        #expect(explicacao.valor == AjudantesDeDireitos.dec("1234.50"))
        #expect(ExplicadorDeDocumentos.validar(gerada(valor: ""))?.valor == nil)
        #expect(ExplicadorDeDocumentos.validar(gerada())?.prazo == nil)
    }

    @Test("Valores à portuguesa: o ponto sozinho com três algarismos é o dos milhares")
    func valorComPontoDeMilhares() {
        #expect(ExplicadorDeDocumentos.valor("1.234") == 1234)
        #expect(ExplicadorDeDocumentos.valor("1.234.567 €") == 1234567)
        #expect(ExplicadorDeDocumentos.valor("1.234,56") == Decimal(string: "1234.56"))
        #expect(ExplicadorDeDocumentos.valor("12.50") == Decimal(string: "12.5"))
        #expect(ExplicadorDeDocumentos.valor("1 450,00 €") == 1450)
    }
}

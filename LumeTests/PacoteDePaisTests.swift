import Foundation
import Testing
@testable import Lume

@Suite("Pacote de país: formato, carregamento e regras visíveis")
struct PacoteDePaisTests {
    private typealias A = AjudantesDeDireitos

    static let jsonMinimo = #"""
    {
      "pais": "PT", "versao": 1, "revistoEm": "2026-10-25",
      "parametros": { "IAS": "537.13" },
      "perguntas": [
        { "id": "habitacao", "bloco": "Casa", "texto": "Onde vives?", "tipo": "escolha",
          "opcoes": [ { "id": "arrendada", "texto": "Numa casa arrendada" } ] }
      ],
      "direitos": [
        { "id": "a", "tema": "casa", "titulo": "Apoio A", "resumo": "R",
          "condicao": { "igual": ["habitacao", "arrendada"] },
          "fontes": [ { "titulo": "Portal da Habitação", "url": "https://www.portaldahabitacao.pt" } ],
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "b", "tema": "casa", "titulo": "Apoio B", "resumo": "R",
          "condicao": { "igual": ["habitacao", "arrendada"] },
          "fontes": [], "revistoEm": "2026-10-25", "estado": "porConfirmar" }
      ],
      "verificacoes": [], "prazos": [], "guias": []
    }
    """#

    @Test("Carrega o pacote mínimo e esconde as regras por confirmar")
    func carregaPacoteMinimo() throws {
        let pacote = try CarregadorDePacote.carregar(Data(Self.jsonMinimo.utf8))
        #expect(pacote.pais == "PT")
        #expect(pacote.visiveis(pacote.direitos).map(\.id) == ["a"])
        #expect(pacote.parametros["IAS"] == A.dec("537.13"))
        #expect(pacote.perguntas.first?.tipo == .escolha)
        #expect(pacote.direitos.first?.quase.isEmpty == true)
    }

    @Test("JSON malformado lança erro em vez de rebentar")
    func jsonMalformadoLancaErro() {
        #expect(throws: (any Error).self) {
            try CarregadorDePacote.carregar(Data("{".utf8))
        }
    }

    @Test("Uma regra com a validade passada fica 'a rever'")
    func regraExpiradaFicaARever() throws {
        let pacote = try CarregadorDePacote.carregar(Data(Self.jsonMinimo.utf8))
        var direito = try #require(pacote.direitos.first)
        let hoje = A.data(2026, 10, 25)

        direito.validaAte = "2026-06-30"
        #expect(direito.aRever(hoje: hoje))
        direito.validaAte = "2026-12-31"
        #expect(!direito.aRever(hoje: hoje))
        direito.validaAte = nil
        #expect(!direito.aRever(hoje: hoje))
    }

    @Test("O pacote de Portugal dentro da app carrega")
    func pacoteDaAppCarrega() throws {
        let pacote = try CarregadorDePacote.portugal.get()
        #expect(pacote.pais == "PT")
    }
}

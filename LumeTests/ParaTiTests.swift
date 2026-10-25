import Foundation
import Testing
@testable import Lume

@Suite("Avisos 'Para ti' no Resumo")
struct ParaTiTests {
    private typealias A = AjudantesDeDireitos

    static let json = #"""
    {
      "pais": "PT", "versao": 1, "revistoEm": "2026-10-25",
      "direitos": [
        { "id": "novo", "tema": "casa", "titulo": "Apoio novo", "resumo": "R",
          "condicao": { "respondido": "x" }, "revistoEm": "2026-10-25", "estado": "confirmada" }
      ],
      "verificacoes": [
        { "id": "pequena", "titulo": "Pequena", "porque": "P", "valorPossivel": { "maximo": "50" },
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "grande", "titulo": "Grande", "porque": "P", "valorPossivel": { "maximo": "600" },
          "revistoEm": "2026-10-25", "estado": "confirmada" }
      ],
      "prazos": [
        { "id": "perto", "titulo": "Perto", "detalhe": "D", "mes": 10, "dia": 28,
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "longe", "titulo": "Longe", "detalhe": "D", "mes": 12, "dia": 31,
          "revistoEm": "2026-10-25", "estado": "confirmada" }
      ]
    }
    """#

    @Test("Prazo perto, depois direito novo, depois a verificação de mais valor — no máximo 3")
    func paraTiOrdem() throws {
        let pacote = try CarregadorDePacote.carregar(Data(Self.json.utf8))
        let prazos = CalendarioDePrazos.proximos(pacote, respostas: Respostas(), hoje: A.data(2026, 10, 25), calendario: A.calendario)
        let novidades = [ResultadoDeDireito(direito: pacote.direitos[0])]

        let avisos = ParaTi.escolher(prazos: prazos, verificacoesPorVer: pacote.verificacoes, novidades: novidades)

        #expect(avisos.map(\.id) == ["prazo-perto", "direito-novo", "verificacao-grande"])
        #expect(avisos.first?.tipo == .prazo)
    }

    @Test("Sem nada, não há avisos")
    func vazio() {
        #expect(ParaTi.escolher(prazos: [], verificacoesPorVer: [], novidades: []).isEmpty)
    }
}

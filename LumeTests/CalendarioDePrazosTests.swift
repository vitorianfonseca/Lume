import Foundation
import Testing
@testable import Lume

@Suite("Prazos anuais")
struct CalendarioDePrazosTests {
    private typealias A = AjudantesDeDireitos

    static let json = #"""
    {
      "pais": "PT", "versao": 1, "revistoEm": "2026-10-25",
      "prazos": [
        { "id": "efatura", "titulo": "Validar faturas", "detalhe": "D", "mes": 2, "ultimoDiaDoMes": true,
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "ppr", "titulo": "PPR", "detalhe": "D", "mes": 12, "dia": 31,
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "independentes", "titulo": "Declaração trimestral", "detalhe": "D", "mes": 1, "dia": 31,
          "mostrarSe": { "verdadeiro": "trabalhaPorContaPropria" },
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "escondido", "titulo": "X", "detalhe": "D", "mes": 11, "dia": 1,
          "revistoEm": "2026-10-25", "estado": "porConfirmar" }
      ]
    }
    """#

    private func pacote() throws -> PacoteDePais {
        try CarregadorDePacote.carregar(Data(Self.json.utf8))
    }

    @Test("O prazo de fevereiro, visto em dezembro, é o do ano seguinte (e respeita o último dia)")
    func prazoDeFevereiroVistoEmDezembro() throws {
        let prazos = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 12, 15), calendario: A.calendario)
        let efatura = try #require(prazos.first { $0.prazo.id == "efatura" })
        #expect(A.calendario.isDate(efatura.data, inSameDayAs: A.data(2027, 2, 28)))
    }

    @Test("Um prazo de hoje é 'hoje', não passado")
    func prazoDeHojeEHoje() throws {
        let prazos = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 12, 31), calendario: A.calendario)
        let ppr = try #require(prazos.first { $0.prazo.id == "ppr" })
        #expect(ppr.diasAte == 0)
        #expect(prazos.first?.prazo.id == "ppr")
    }

    @Test("Um prazo de outro ramo não aparece; por confirmar também não")
    func escondePorRamo() throws {
        let respostas = Respostas(valores: ["trabalhaPorContaPropria": .booleano(false)])
        let ids = CalendarioDePrazos.proximos(try pacote(), respostas: respostas, hoje: A.data(2026, 10, 25), calendario: A.calendario).map(\.prazo.id)
        #expect(!ids.contains("independentes"))
        #expect(!ids.contains("escondido"))

        let semResposta = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 10, 25), calendario: A.calendario).map(\.prazo.id)
        #expect(semResposta.contains("independentes"))
    }

    @Test("A idade conta nas condições dos prazos (calculada da data de nascimento)")
    func idadeDerivadaNosPrazos() throws {
        let json = #"""
        { "pais": "PT", "versao": 1, "revistoEm": "2026-10-25",
          "prazos": [ { "id": "jovem", "titulo": "Só jovens", "detalhe": "D", "mes": 12, "dia": 31,
                        "mostrarSe": { "menorQue": ["idade", "36"] },
                        "revistoEm": "2026-10-25", "estado": "confirmada" } ] }
        """#
        let pacote = try CarregadorDePacote.carregar(Data(json.utf8))
        let velho = Respostas(valores: ["dataDeNascimento": .data(A.data(1966, 3, 1))])
        let ids = CalendarioDePrazos.proximos(pacote, respostas: velho, hoje: A.data(2026, 10, 25), calendario: A.calendario).map(\.prazo.id)
        #expect(!ids.contains("jovem"))
    }

    @Test("Ordenados por data")
    func ordenados() throws {
        let prazos = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 10, 25), calendario: A.calendario)
        #expect(prazos.map(\.prazo.id) == ["ppr", "independentes", "efatura"])
    }
}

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
          "revistoEm": "2026-10-25", "estado": "porConfirmar" },
        { "id": "soEmDoisMilEVinteESeis", "titulo": "Último dia do programa", "detalhe": "D", "mes": 12, "dia": 30,
          "ano": 2026, "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "foraDePrazo", "titulo": "Regra antiga", "detalhe": "D", "mes": 1, "dia": 5,
          "revistoEm": "2025-01-01", "validaAte": "2025-12-31", "estado": "confirmada" }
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

        // Sem resposta, também não: só os prazos que sabemos que são teus.
        let semResposta = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 10, 25), calendario: A.calendario).map(\.prazo.id)
        #expect(!semResposta.contains("independentes"))

        let comResposta = Respostas(valores: ["trabalhaPorContaPropria": .booleano(true)])
        let ids2 = CalendarioDePrazos.proximos(try pacote(), respostas: comResposta, hoje: A.data(2026, 10, 25), calendario: A.calendario).map(\.prazo.id)
        #expect(ids2.contains("independentes"))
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
        #expect(prazos.map(\.prazo.id) == ["soEmDoisMilEVinteESeis", "ppr", "foraDePrazo", "efatura"])
    }

    @Test("Um prazo de um só ano não volta no ano seguinte")
    func prazoDeUmSoAno() throws {
        let emNovembro = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 11, 1), calendario: A.calendario)
        #expect(emNovembro.contains { $0.prazo.id == "soEmDoisMilEVinteESeis" })
        let depois = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 12, 31), calendario: A.calendario)
        #expect(!depois.contains { $0.prazo.id == "soEmDoisMilEVinteESeis" })
    }

    @Test("Só se avisam os prazos de regras ainda válidas")
    func naoAvisaRegrasForaDePrazo() throws {
        let prazos = CalendarioDePrazos.proximos(try pacote(), respostas: Respostas(), hoje: A.data(2026, 12, 20), calendario: A.calendario)
        #expect(prazos.contains { $0.prazo.id == "foraDePrazo" })
        let aAvisar = NotificadorDePrazos.aAvisar(prazos, hoje: A.data(2026, 12, 20), calendario: A.calendario)
        #expect(!aAvisar.contains { $0.prazo.id == "foraDePrazo" })
        #expect(aAvisar.contains { $0.prazo.id == "ppr" })
    }
}

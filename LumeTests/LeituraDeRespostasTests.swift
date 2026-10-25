import Foundation
import Testing
@testable import Lume

@Suite("Leitura das respostas: porque aparece e o que falta responder")
struct LeituraDeRespostasTests {
    private typealias A = AjudantesDeDireitos

    private var pacote: PacoteDePais {
        get throws { try CarregadorDePacote.carregar(Data(MotorDeDireitosTests.json.utf8)) }
    }

    private func pergunta(_ id: String) throws -> Pergunta {
        try #require(try pacote.perguntas.first { $0.id == id })
    }

    private func direito(_ id: String) throws -> Direito {
        try #require(try pacote.direitos.first { $0.id == id })
    }

    @Test("Uma escolha mostra o texto da opção, não o id")
    func escolhaPeloTexto() throws {
        #expect(LeituraDeRespostas.legivel(.texto("arrendada"), pergunta: try pergunta("habitacao"), calendario: A.calendario) == "Arrendada")
    }

    @Test("Sim/não, números e 'não sei' em português")
    func outrosValores() {
        #expect(LeituraDeRespostas.legivel(.booleano(true), pergunta: nil, calendario: A.calendario) == "Sim")
        #expect(LeituraDeRespostas.legivel(.booleano(false), pergunta: nil, calendario: A.calendario) == "Não")
        #expect(LeituraDeRespostas.legivel(.numero(2), pergunta: nil, calendario: A.calendario) == "2")
        #expect(LeituraDeRespostas.legivel(.naoSei, pergunta: nil, calendario: A.calendario) == "Não sei")
    }

    @Test("Porque aparece: as respostas que contaram, pela ordem do questionário")
    func porqueAparece() throws {
        var respostas = Respostas()
        respostas["habitacao"] = .texto("arrendada")
        respostas["dataDeNascimento"] = .data(A.data(1995, 3, 3))
        respostas["temFilhos"] = .booleano(true)

        let linhas = LeituraDeRespostas.porqueAparece(try direito("renda"), pacote: try pacote, respostas: respostas, calendario: A.calendario)
        // A idade vem da data de nascimento; os filhos não contam para este direito.
        #expect(linhas.map(\.pergunta) == ["Quando nasceste?", "Onde vives?"])
        #expect(linhas.last?.resposta == "Arrendada")
    }

    @Test("Em falta: as perguntas por responder (ou com 'não sei') de que o direito depende")
    func emFalta() throws {
        var respostas = Respostas()
        respostas["habitacao"] = .texto("arrendada")
        respostas["dataDeNascimento"] = .naoSei

        let falta = LeituraDeRespostas.emFalta(try direito("renda"), pacote: try pacote, respostas: respostas)
        #expect(falta.map(\.id) == ["dataDeNascimento"])
    }
}

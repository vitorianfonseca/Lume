import Foundation
import Testing
@testable import Lume

@Suite("Motor de direitos e questionário")
struct MotorDeDireitosTests {
    private typealias A = AjudantesDeDireitos

    static let json = #"""
    {
      "pais": "PT", "versao": 1, "revistoEm": "2026-10-25",
      "perguntas": [
        { "id": "dataDeNascimento", "bloco": "Tu", "texto": "Quando nasceste?", "tipo": "data" },
        { "id": "habitacao", "bloco": "Casa", "texto": "Onde vives?", "tipo": "escolha",
          "opcoes": [ { "id": "arrendada", "texto": "Arrendada" }, { "id": "pais", "texto": "Com os pais" } ] },
        { "id": "temFilhos", "bloco": "Agregado", "texto": "Tens filhos?", "tipo": "simNao" },
        { "id": "quantosFilhos", "bloco": "Agregado", "texto": "Quantos?", "tipo": "numero",
          "mostrarSe": { "verdadeiro": "temFilhos" } }
      ],
      "direitos": [
        { "id": "renda", "tema": "casa", "titulo": "Apoio à renda", "resumo": "R",
          "condicao": { "todas": [ { "menorQue": ["idade", "36"] }, { "igual": ["habitacao", "arrendada"] },
                                   { "verdadeiro": "contratoRegistado" } ] },
          "quase": [ { "condicao": { "todas": [ { "menorQue": ["idade", "36"] }, { "igual": ["habitacao", "arrendada"] } ] },
                       "passoEmFalta": "Regista o contrato nas Finanças" } ],
          "estimativa": { "maximo": "100", "periodo": "mes" },
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "casaJovem", "tema": "casa", "titulo": "Primeira casa", "resumo": "R",
          "condicao": { "igual": ["habitacao", "propria"] },
          "futuro": { "menorQue": ["idade", "36"] }, "futuroTexto": "Quando comprares casa.",
          "revistoEm": "2026-10-25", "estado": "confirmada" },
        { "id": "escondido", "tema": "casa", "titulo": "Por confirmar", "resumo": "R",
          "condicao": { "igual": ["habitacao", "arrendada"] },
          "revistoEm": "2026-10-25", "estado": "porConfirmar" }
      ]
    }
    """#

    private let hoje = A.data(2026, 10, 25)

    private func pacote() throws -> PacoteDePais {
        try CarregadorDePacote.carregar(Data(Self.json.utf8))
    }

    private func respostas(_ valores: [String: ValorDeResposta]) -> Respostas {
        var base: [String: ValorDeResposta] = ["dataDeNascimento": .data(A.data(1999, 3, 1))]
        base.merge(valores) { _, novo in novo }
        return Respostas(valores: base)
    }

    private func avaliar(_ valores: [String: ValorDeResposta]) throws -> ResultadoDosDireitos {
        MotorDeDireitos.avaliar(try pacote(), respostas: respostas(valores), hoje: hoje, calendario: A.calendario)
    }

    @Test("Quando tudo cumpre, tens direito")
    func temDireitoQuandoTudoCumpre() throws {
        let r = try avaliar(["habitacao": .texto("arrendada"), "contratoRegistado": .booleano(true)])
        #expect(r.temDireito.map(\.direito.id) == ["renda"])
    }

    @Test("Não sei vai para 'talvez', nunca para 'tens direito' nem desaparece")
    func naoSeiVaiParaTalvez() throws {
        let r = try avaliar(["habitacao": .naoSei, "contratoRegistado": .booleano(true)])
        #expect(r.talvez.map(\.direito.id).contains("renda"))
        #expect(!r.temDireito.map(\.direito.id).contains("renda"))
    }

    @Test("Quase: diz o passo que falta")
    func quaseComPassoEmFalta() throws {
        let r = try avaliar(["habitacao": .texto("arrendada"), "contratoRegistado": .booleano(false)])
        let quase = try #require(r.quase.first { $0.direito.id == "renda" })
        #expect(quase.passoEmFalta == "Regista o contrato nas Finanças")
    }

    @Test("Futuro: o que vais ter quando a vida mudar")
    func futuroQuandoAindaNaoSeAplica() throws {
        let r = try avaliar(["habitacao": .texto("pais")])
        #expect(r.futuro.map(\.direito.id).contains("casaJovem"))
        // No futuro não "falta" nada: o texto do futuro vive no direito.
        #expect(r.futuro.allSatisfy { $0.passoEmFalta == nil })
    }

    @Test("Uma regra por confirmar nunca aparece")
    func porConfirmarNuncaAparece() throws {
        let r = try avaliar(["habitacao": .texto("arrendada"), "contratoRegistado": .booleano(true)])
        let todos = (r.temDireito + r.quase + r.talvez + r.futuro).map(\.direito.id)
        #expect(!todos.contains("escondido"))
    }

    @Test("Um apoio mensal conta doze vezes no valor do ano")
    func valorAnualizado() throws {
        let r = try avaliar(["habitacao": .texto("arrendada"), "contratoRegistado": .booleano(true)])
        #expect(r.valorEstimadoMaximo == 1200)
    }

    @Test("Uma pergunta escondida pelo ramo não conta para o progresso")
    func perguntaEscondidaPorRamo() throws {
        let pacote = try pacote()
        let semFilhos = respostas(["habitacao": .texto("pais"), "temFilhos": .booleano(false)])
        #expect(!Questionario.visiveis(pacote, semFilhos).map(\.id).contains("quantosFilhos"))
        #expect(Questionario.progresso(pacote, semFilhos) == 1)
        #expect(Questionario.seguinte(pacote, semFilhos) == nil)

        let comFilhos = respostas(["habitacao": .texto("pais"), "temFilhos": .booleano(true)])
        #expect(Questionario.seguinte(pacote, comFilhos)?.id == "quantosFilhos")
        #expect(Questionario.progresso(pacote, comFilhos) == 0.75)
    }

    @Test("Os blocos contam perguntas visíveis e respondidas")
    func blocos() throws {
        let pacote = try pacote()
        let r = respostas(["temFilhos": .booleano(true)])
        let agregado = try #require(Questionario.blocos(pacote, r).first { $0.bloco == "Agregado" })
        #expect(agregado.total == 2)
        #expect(agregado.respondidas == 1)
    }
}

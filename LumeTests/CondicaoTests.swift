import Foundation
import Testing
@testable import Lume

@Suite("Condições do motor de direitos: sim, não e não sei")
struct CondicaoTests {
    private typealias A = AjudantesDeDireitos

    @Test("A idade muda exatamente no dia dos anos")
    func idadeNoDiaDosAnos() {
        let nascimento = A.data(1991, 10, 25)
        let respostas = Respostas(valores: ["dataDeNascimento": .data(nascimento)])

        let noDia = respostas.comDerivados(hoje: A.data(2026, 10, 25), calendario: A.calendario)
        #expect(noDia["idade"] == .numero(35))

        let naVespera = respostas.comDerivados(hoje: A.data(2026, 10, 24), calendario: A.calendario)
        #expect(naVespera["idade"] == .numero(34))
    }

    @Test("menorQue no limite: 35 cumpre, 36 não")
    func menorQueNoLimite() throws {
        let condicao = try A.condicao(#"{"menorQue":["idade","36"]}"#)
        #expect(condicao.avaliar(Respostas(valores: ["idade": .numero(35)])) == .sim)
        #expect(condicao.avaliar(Respostas(valores: ["idade": .numero(36)])) == .nao)
    }

    @Test("Não sei, ou sem resposta, dá desconhecido")
    func naoSeiDaDesconhecido() throws {
        let condicao = try A.condicao(#"{"igual":["habitacao","arrendada"]}"#)
        #expect(condicao.avaliar(Respostas(valores: ["habitacao": .naoSei])) == .desconhecido)
        #expect(condicao.avaliar(Respostas(valores: [:])) == .desconhecido)
        #expect(condicao.avaliar(Respostas(valores: ["habitacao": .texto("arrendada")])) == .sim)
    }

    @Test("Um 'não' decide o 'todas'; um 'sim' decide o 'alguma', mesmo com desconhecidos")
    func curtoCircuito() throws {
        let respostas = Respostas(valores: ["a": .booleano(false), "b": .naoSei, "c": .booleano(true)])
        let todas = try A.condicao(#"{"todas":[{"verdadeiro":"a"},{"verdadeiro":"b"}]}"#)
        let alguma = try A.condicao(#"{"alguma":[{"verdadeiro":"c"},{"verdadeiro":"b"}]}"#)
        let soDesconhecido = try A.condicao(#"{"todas":[{"verdadeiro":"c"},{"verdadeiro":"b"}]}"#)
        #expect(todas.avaliar(respostas) == .nao)
        #expect(alguma.avaliar(respostas) == .sim)
        #expect(soDesconhecido.avaliar(respostas) == .desconhecido)
    }

    @Test("O JSON aninhado decodifica para os casos certos")
    func decodificaJSON() throws {
        let condicao = try A.condicao(#"""
        {"todas":[{"alguma":[{"em":["situacao",["estudante","contaDeOutrem"]]},{"contem":["apoios","abono"]}]},
                  {"nao":{"maiorOuIgual":["idade","36"]}},
                  {"respondido":"habitacao"}]}
        """#)
        #expect(condicao == .todas([
            .alguma([.em(campo: "situacao", valores: ["estudante", "contaDeOutrem"]), .contem(campo: "apoios", valor: "abono")]),
            .nao(.maiorOuIgual(campo: "idade", valor: 36)),
            .respondido(campo: "habitacao"),
        ]))
    }

    @Test("respondido nunca é desconhecido")
    func respondidoNuncaDesconhecido() throws {
        let condicao = try A.condicao(#"{"respondido":"habitacao"}"#)
        #expect(condicao.avaliar(Respostas(valores: [:])) == .nao)
        #expect(condicao.avaliar(Respostas(valores: ["habitacao": .naoSei])) == .sim)
    }
}

@Suite("Condições sobre perguntas de várias opções")
struct CondicaoDeVariasOpcoesTests {
    private let estudanteATrabalhar = Respostas(valores: ["situacao": .opcoes(["estudante", "contaDeOutrem"])])

    @Test("Estudante e a trabalhar conta para os dois lados")
    func duasSituacoes() {
        #expect(Condicao.igual(campo: "situacao", valor: "estudante").avaliar(estudanteATrabalhar) == .sim)
        #expect(Condicao.igual(campo: "situacao", valor: "contaDeOutrem").avaliar(estudanteATrabalhar) == .sim)
        #expect(Condicao.igual(campo: "situacao", valor: "desempregado").avaliar(estudanteATrabalhar) == .nao)
        #expect(Condicao.em(campo: "situacao", valores: ["desempregado", "estudante"]).avaliar(estudanteATrabalhar) == .sim)
        #expect(Condicao.em(campo: "situacao", valores: ["desempregado", "reformado"]).avaliar(estudanteATrabalhar) == .nao)
    }

    @Test("Uma resposta antiga, de escolha única, continua a valer")
    func respostaAntiga() {
        let antiga = Respostas(valores: ["situacao": .texto("estudante")])
        #expect(Condicao.igual(campo: "situacao", valor: "estudante").avaliar(antiga) == .sim)
        #expect(Condicao.contem(campo: "situacao", valor: "estudante").avaliar(antiga) == .sim)
    }

    @Test("No pacote PT, um estudante a trabalhar com contrato não é perguntado pelos descontos, e o contrato é")
    func ramosDoPacote() throws {
        let pacote = try CarregadorDePacote.portugal.get()
        var respostas = estudanteATrabalhar
        let ids = Questionario.visiveis(pacote, respostas).map(\.id)
        #expect(ids.contains("tipoDeContrato"))
        #expect(!ids.contains("descontos"))
        // Quem trabalha é perguntado pelo rendimento, mesmo sem a dos descontos.
        #expect(ids.contains("rendimentoMensalEscalao"))

        // Com contrato, há o estatuto de trabalhador-estudante.
        respostas["tipoDeContrato"] = .texto("aTermo")
        respostas["residenteEmPortugal"] = .booleano(true)
        let comContrato = MotorDeDireitos.avaliar(pacote, respostas: respostas, hoje: .now, calendario: .current)
        #expect(comContrato.temDireito.map(\.id).contains("trabalhadorEstudante"))

        // Sem contrato, os descontos voltam a ser pergunta e o estatuto não se aplica.
        respostas["tipoDeContrato"] = .texto("semContrato")
        #expect(Questionario.visiveis(pacote, respostas).map(\.id).contains("descontos"))
        let semContrato = MotorDeDireitos.avaliar(pacote, respostas: respostas, hoje: .now, calendario: .current)
        #expect(!semContrato.temDireito.map(\.id).contains("trabalhadorEstudante"))
    }
}

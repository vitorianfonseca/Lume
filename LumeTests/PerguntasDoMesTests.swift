import Foundation
import Testing
@testable import Lume

@Suite("Divisão: as perguntas deste mês mudam com os dados e a época")
struct PerguntasDoMesTests {
    private let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()

    private func contexto(mes: Int, categorias: [PerguntasDoMes.CategoriaNoMesAnterior] = [], rendimento: PerguntasDoMes.Rendimento = .init(variavel: false, habitual: nil, recebido: 1000)) -> PerguntasDoMes.Contexto {
        .init(
            hoje: calendario.date(from: DateComponents(year: 2026, month: mes, day: 2, hour: 12))!,
            categoriasMesAnterior: categorias, fidelizacoesAAcabar: [], metasComPrazo: [], rendimento: rendimento
        )
    }

    private func ids(_ c: PerguntasDoMes.Contexto) -> [String] {
        PerguntasDoMes.gerar(c, calendario: calendario).map(\.id)
    }

    @Test("A época entra nas perguntas")
    func epoca() {
        #expect(ids(contexto(mes: 9)).contains("aulas"))
        #expect(ids(contexto(mes: 12)).contains("natal"))
        #expect(ids(contexto(mes: 7)).contains("ferias"))
        #expect(ids(contexto(mes: 5)).contains("irs"))
        #expect(!ids(contexto(mes: 10)).contains("natal"))
    }

    @Test("Categoria que passou o limite no mês passado: aumentar ou apertar")
    func passouOLimite() throws {
        let perguntas = PerguntasDoMes.gerar(contexto(mes: 10, categorias: [.init(nome: "Restauração", limite: 100, gasto: 140)]), calendario: calendario)
        let pergunta = try #require(perguntas.first { $0.id == "limite:Restauração" })
        guard case .escolha(let opcoes) = pergunta.tipo else { Issue.record("Não é escolha"); return }
        #expect(opcoes.map(\.id) == ["aumentar", "apertar", "igual"])
    }

    @Test("Categoria onde sobrou bastante: baixar?")
    func sobrou() {
        #expect(ids(contexto(mes: 10, categorias: [.init(nome: "Lazer", limite: 100, gasto: 40)])).contains("sobrou:Lazer"))
        #expect(!ids(contexto(mes: 10, categorias: [.init(nome: "Lazer", limite: 100, gasto: 90)])).contains("sobrou:Lazer"))
    }

    @Test("Rendimento fixo que veio diferente: foi um extra?")
    func extra() {
        #expect(ids(contexto(mes: 10, rendimento: .init(variavel: false, habitual: 1000, recebido: 1200))).contains("extra"))
        #expect(!ids(contexto(mes: 10, rendimento: .init(variavel: false, habitual: 1000, recebido: 1000))).contains("extra"))
        #expect(!ids(contexto(mes: 10, rendimento: .init(variavel: true, habitual: 1000, recebido: 1200))).contains("extra"))
    }

    @Test("A última pergunta é sempre a aberta")
    func ultimaAberta() {
        let perguntas = PerguntasDoMes.gerar(contexto(mes: 10), calendario: calendario)
        #expect(perguntas.last?.id == "diferente")
        #expect(perguntas.last?.tipo == .texto)
    }

    @Test("Respostas antigas, sem os campos novos, continuam a ler-se")
    func respostasAntigas() throws {
        let antigo = #"{"agregado":"casal","habitacao":700,"dividas":0,"objetivo":"emergencia","percentagemDePoupanca":10,"prioridades":{},"estilo":"equilibrado","rendimento":"fixo","nota":"x"}"#
        let r = try JSONDecoder().decode(RespostasDaDivisao.self, from: Data(antigo.utf8))
        #expect(r.agregado == .casal)
        #expect(r.habitacao == 700)
        #expect(r.transporte == .nenhum)
        #expect(r.perfilRespondidoEm == nil)
        #expect(r.respostasDoMes.isEmpty)
    }

    @Test("O pedido ao modelo leva o perfil e as respostas deste mês")
    func pedido() {
        var r = RespostasDaDivisao()
        r.transporte = .carro
        r.respostasDoMes = ["limite:Restauração": "aumentar", "diferente": "Faço anos"]
        let perguntas = PerguntasDoMes.gerar(contexto(mes: 10, categorias: [.init(nome: "Restauração", limite: 100, gasto: 140)]), calendario: calendario)
        let c = ContextoDaDivisao(total: 1000, categorias: [], metas: [], perguntasDoMes: perguntas)
        let texto = PedidoDeDivisao.descricao(r, c)
        #expect(texto.contains("Transporte: carro"))
        #expect(texto.contains("Este mês:"))
        #expect(texto.contains("Aumentar o limite"))
        #expect(texto.contains("Faço anos"))
    }

    @Test("Pelas regras, aumentar o limite dá mais do que deixar igual")
    func regrasAumentar() async throws {
        let categorias = [
            ContextoDaDivisao.CategoriaNoContexto(nome: "Restauração", limiteAtual: 100, mediaGasta: 100, fixos: 0),
            ContextoDaDivisao.CategoriaNoContexto(nome: "Lazer", limiteAtual: 100, mediaGasta: 100, fixos: 0),
        ]
        let c = ContextoDaDivisao(total: 1000, categorias: categorias, metas: [])
        var igual = RespostasDaDivisao()
        igual.percentagemDePoupanca = 10
        var aumentar = igual
        aumentar.respostasDoMes = ["limite:Restauração": "aumentar"]
        let a = try await DivisaoPorRegras().propor(igual, contexto: c)
        let b = try await DivisaoPorRegras().propor(aumentar, contexto: c)
        let antes = try #require(a.partes.first { $0.categoria == "Restauração" }?.valor)
        let depois = try #require(b.partes.first { $0.categoria == "Restauração" }?.valor)
        #expect(depois > antes)
    }
}

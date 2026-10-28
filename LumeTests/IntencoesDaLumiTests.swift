import Foundation
import Testing
@testable import Lume

@Suite("Lumi: perceber o que a pessoa pede")
struct IntencoesDaLumiTests {
    private let hoje: Date = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario.date(from: DateComponents(year: 2026, month: 10, day: 20, hour: 12))!
    }()

    private let subscricoes = ["Netflix", "Spotify", "Ginásio"]

    private func regras(_ texto: String) -> IntencaoDaLumi {
        ClassificadorPorRegras.classificar(texto, subscricoes: subscricoes, hoje: hoje)
    }

    @Test("Onde gasto mais, em português e em inglês", arguments: ["Onde gasto mais?", "onde é que gastei mais este mês", "Where do I spend the most?"])
    func gastos(_ texto: String) {
        #expect(regras(texto) == .gastos(.esteMes))
    }

    @Test("O mês passado e um mês pelo nome")
    func periodos() {
        #expect(regras("e no mês passado, onde gastei mais?") == .gastos(.mesPassado))
        #expect(regras("what did I spend last month") == .gastos(.mesPassado))
        #expect(regras("quanto gastei em setembro?") == .gastos(.mes(ano: 2026, mes: 9)))
        #expect(regras("gastos de dezembro") == .gastos(.mes(ano: 2025, mes: 12)))
        #expect(regras("E no mês passado?") == .gastos(.mesPassado))
        #expect(regras("And last month?") == .gastos(.mesPassado))
    }

    @Test("Dinheiro extra com o valor", arguments: [
        ("recebi 10 €", "10"), ("Ganhei 10,50 euros a mais", "10.5"), ("I got 25 extra", "25"), ("entraram 120€, organiza", "120"),
    ])
    func repartir(_ caso: (String, String)) {
        #expect(regras(caso.0) == .repartir(Decimal(string: caso.1)!))
    }

    @Test("Valores com separador de milhares não se leem como cêntimos", arguments: [
        ("recebi 1.250 €", "1250"), ("recebi 1 250 €", "1250"), ("I got 1,250.50 extra", "1250.5"), ("recebi 1.250,50 €", "1250.5"),
    ])
    func milhares(_ caso: (String, String)) {
        #expect(regras(caso.0) == .repartir(Decimal(string: caso.1)!))
    }

    @Test("Os meses casam com palavras inteiras: «maior» não é maio, «May» no fim conta")
    func mesesPalavrasInteiras() {
        #expect(regras("Qual é a minha maior despesa? onde gasto mais") == .gastos(.esteMes))
        #expect(regras("How much did I spend in May?") == .gastos(.mes(ano: 2026, mes: 5)))
    }

    @Test("O valor a repartir vem sempre do texto, nunca do modelo")
    func valorDoTexto() throws {
        let json = #"{"intencao":"repartir","periodo":"","mes":"","valor":"999","subscricao":""}"#
        #expect(try ClassificadorClaude.ler(Data(json.utf8), texto: "ganhei 10 € a meio do mês", subscricoes: []) == .repartir(10))
        let semValor = #"{"intencao":"repartir","periodo":"","mes":"","valor":"","subscricao":""}"#
        #expect(try ClassificadorClaude.ler(Data(semValor.utf8), texto: "recebi 25 euros", subscricoes: []) == .repartir(25))
    }

    @Test("Cancelar casa com o nome da subscrição, sem acentos nem maiúsculas")
    func cancelar() {
        #expect(regras("cancela a netflix por mim") == .cancelar("Netflix"))
        #expect(regras("cancel my gym... ginasio") == .cancelar("Ginásio"))
        #expect(regras("quero cancelar uma subscrição") == .cancelar(nil))
    }

    @Test("Subscrições, poupar, organizar e o resto")
    func outras() {
        #expect(regras("Que subscrições não valem a pena?") == .subscricoes)
        #expect(regras("which subscriptions are worth it") == .subscricoes)
        #expect(regras("Onde posso poupar?") == .poupar)
        #expect(regras("how can I save money") == .poupar)
        #expect(regras("Organiza o meu mês") == .organizarMes)
        #expect(regras("olá") == .ola)
        #expect(regras("escreve-me um poema sobre o mar") == .foraDoAmbito)
    }

    @Test("A resposta do Claude passa a intenção; o valor vem do texto da pessoa")
    func lerClaude() throws {
        let json = #"{"intencao":"repartir","periodo":"","mes":"","valor":"10.50","subscricao":""}"#
        #expect(try ClassificadorClaude.ler(Data(json.utf8), texto: "recebi 10,50 €", subscricoes: subscricoes) == .repartir(Decimal(string: "10.5")!))
        let gastos = #"{"intencao":"gastos","periodo":"mes","mes":"2026-09","valor":"","subscricao":""}"#
        #expect(try ClassificadorClaude.ler(Data(gastos.utf8), texto: "x", subscricoes: subscricoes) == .gastos(.mes(ano: 2026, mes: 9)))
        let cancelar = #"{"intencao":"cancelar","periodo":"","mes":"","valor":"","subscricao":"netflix"}"#
        #expect(try ClassificadorClaude.ler(Data(cancelar.utf8), texto: "x", subscricoes: subscricoes) == .cancelar("Netflix"))
        let livre = #"{"intencao":"perguntaLivre","periodo":"","mes":"","valor":"","subscricao":""}"#
        #expect(try ClassificadorClaude.ler(Data(livre.utf8), texto: "quanto no Lidl?", subscricoes: subscricoes) == .perguntaLivre("quanto no Lidl?"))
    }
}

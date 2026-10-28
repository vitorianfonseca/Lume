import Foundation
import Testing
@testable import Lume

@Suite("Lumi: análise de gastos, poupança e subscrições")
struct AnaliseDaLumiTests {
    private let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()

    private func data(_ ano: Int, _ mes: Int, _ dia: Int) -> Date {
        calendario.date(from: DateComponents(year: ano, month: mes, day: dia, hour: 12))!
    }

    private func eur(_ texto: String) -> Decimal {
        Decimal(string: texto, locale: Locale(identifier: "en_US_POSIX"))!
    }

    private func despesa(_ valor: String, _ categoria: String?, _ dia: Date, loja: String? = nil, descricao: String = "") -> AnaliseDaLumi.Movimento {
        .init(valor: eur(valor), tipo: .despesa, data: dia, categoria: categoria, loja: loja, descricao: descricao)
    }

    private func fotografia(
        movimentos: [AnaliseDaLumi.Movimento] = [],
        categorias: [AnaliseDaLumi.CategoriaF] = [],
        recorrentes: [AnaliseDaLumi.RecorrenteF] = [],
        hoje: Date? = nil
    ) -> AnaliseDaLumi.Fotografia {
        .init(movimentos: movimentos, categorias: categorias, recorrentes: recorrentes, metas: [], hoje: hoje ?? data(2026, 10, 20), calendario: calendario)
    }

    @Test("Onde gasto mais: categorias por ordem e comparação com o mês anterior")
    func gastosPorCategoria() {
        let f = fotografia(movimentos: [
            despesa("120", "Supermercado", data(2026, 10, 3), loja: "Pingo Doce"),
            despesa("45.50", "Restauração", data(2026, 10, 5), loja: "Time Out"),
            despesa("30", "Supermercado", data(2026, 10, 9), loja: "Lidl"),
            despesa("100", "Supermercado", data(2026, 9, 9)),
            despesa("80", "Restauração", data(2026, 9, 12)),
            .init(valor: 900, tipo: .receita, data: data(2026, 10, 1), categoria: nil, loja: nil, descricao: "Salário"),
        ])
        let resumo = AnaliseDaLumi.gastos(f, ano: 2026, mes: 10)
        #expect(resumo.total == eur("195.50"))
        #expect(resumo.totalAnterior == 180)
        #expect(resumo.categorias.map(\.nome) == ["Supermercado", "Restauração"])
        #expect(resumo.categorias[0].valor == 150)
        #expect(resumo.categorias[0].anterior == 100)
        #expect(resumo.categorias[1].anterior == 80)
        #expect(resumo.lojas.first?.nome == "Pingo Doce")
    }

    @Test("Muitas compras pequenas no mesmo sítio viram um sinal de poupança")
    func pequenasCompras() {
        let cafes = (1...8).map { despesa("1.20", "Restauração", data(2026, 10, $0), loja: "Café Central") }
        let sinais = AnaliseDaLumi.poupancas(fotografia(movimentos: cafes))
        #expect(sinais.contains(.pequenasCompras(nome: "Café Central", vezes: 8, total: eur("9.60"))))
    }

    @Test("Categoria acima do limite deste mês é sinal, com o excesso exato")
    func acimaDoLimite() {
        let f = fotografia(
            movimentos: [despesa("63.60", "Restauração", data(2026, 10, 4))],
            categorias: [.init(nome: "Restauração", limite: 60)]
        )
        #expect(AnaliseDaLumi.poupancas(f).contains(.acimaDoLimite(categoria: "Restauração", excesso: eur("3.60"))))
    }

    @Test("Categoria que subiu mais de 20% e 15 € face à média de 3 meses")
    func subiu() {
        let f = fotografia(movimentos: [
            despesa("100", "Lazer", data(2026, 7, 5)),
            despesa("100", "Lazer", data(2026, 8, 5)),
            despesa("100", "Lazer", data(2026, 9, 5)),
            despesa("140", "Lazer", data(2026, 10, 5)),
        ])
        #expect(AnaliseDaLumi.poupancas(f).contains(.subiu(categoria: "Lazer", atual: 140, media: 100)))
    }

    @Test("A média só conta os meses em que já havia registos — sem histórico não há subida")
    func mediaSoComHistorico() {
        let f = fotografia(movimentos: [
            despesa("100", "Casa", data(2026, 9, 5)),
            despesa("700", "Casa", data(2026, 10, 5)),
        ])
        #expect(!AnaliseDaLumi.poupancas(f).contains { if case .subiu = $0 { true } else { false } })

        let comHistorico = fotografia(movimentos: [
            despesa("100", "Lazer", data(2026, 8, 5)),
            despesa("100", "Lazer", data(2026, 9, 5)),
            despesa("150", "Lazer", data(2026, 10, 5)),
        ])
        #expect(AnaliseDaLumi.poupancas(comHistorico).contains(.subiu(categoria: "Lazer", atual: 150, media: 100)))
    }

    @Test("Subscrição que subiu de preço fica a rever")
    func subscricaoSubiu() {
        let netflix = AnaliseDaLumi.RecorrenteF(
            id: UUID(), nome: "Netflix", valor: eur("9.99"), ativa: true, eSubscricao: true,
            fimDaFidelizacao: nil, ultimaPerguntaDeUso: data(2026, 10, 1), pagamentos: [eur("7.99"), eur("9.99")]
        )
        let veredicto = try! #require(AnaliseDaLumi.subscricoes(fotografia(recorrentes: [netflix])).first)
        #expect(veredicto.rever)
        #expect(veredicto.porAno == eur("119.88"))
        #expect(veredicto.motivos.contains(.subiuPreco(de: eur("7.99"), para: eur("9.99"))))
    }

    @Test("Dois serviços de streaming ao mesmo tempo ficam marcados como repetidos")
    func repetidas() {
        let recentes = data(2026, 10, 1)
        let netflix = AnaliseDaLumi.RecorrenteF(id: UUID(), nome: "Netflix", valor: 10, ativa: true, eSubscricao: true, fimDaFidelizacao: nil, ultimaPerguntaDeUso: recentes, pagamentos: [])
        let hbo = AnaliseDaLumi.RecorrenteF(id: UUID(), nome: "HBO Max", valor: 6, ativa: true, eSubscricao: true, fimDaFidelizacao: nil, ultimaPerguntaDeUso: recentes, pagamentos: [])
        let veredictos = AnaliseDaLumi.subscricoes(fotografia(recorrentes: [netflix, hbo]))
        #expect(veredictos.first { $0.nome == "HBO Max" }?.motivos.contains(.repetida(com: "Netflix")) == true)
        #expect(veredictos.first { $0.nome == "Netflix" }?.motivos.contains(.repetida(com: "HBO Max")) == true)
    }

    @Test("Subscrições inativas e contas fixas não entram")
    func soSubscricoesAtivas() {
        let inativa = AnaliseDaLumi.RecorrenteF(id: UUID(), nome: "Spotify", valor: 11, ativa: false, eSubscricao: true, fimDaFidelizacao: nil, ultimaPerguntaDeUso: nil, pagamentos: [])
        let renda = AnaliseDaLumi.RecorrenteF(id: UUID(), nome: "Renda", valor: 700, ativa: true, eSubscricao: false, fimDaFidelizacao: nil, ultimaPerguntaDeUso: nil, pagamentos: [])
        #expect(AnaliseDaLumi.subscricoes(fotografia(recorrentes: [inativa, renda])).isEmpty)
    }

    @Test("Uso por confirmar há mais de 90 dias é motivo para rever")
    func semUso() {
        let ginasio = AnaliseDaLumi.RecorrenteF(id: UUID(), nome: "Ginásio", valor: 30, ativa: true, eSubscricao: true, fimDaFidelizacao: nil, ultimaPerguntaDeUso: data(2026, 5, 1), pagamentos: [])
        let veredicto = AnaliseDaLumi.subscricoes(fotografia(recorrentes: [ginasio])).first
        #expect(veredicto?.motivos.contains(.semConfirmarUso) == true)
    }
}

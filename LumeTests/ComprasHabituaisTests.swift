import Foundation
import Testing
@testable import Lume

struct ComprasHabituaisTests {
    private var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return c
    }

    private var hoje: Date { calendario.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 12))! }

    private func registo(_ titulo: String, _ valor: Decimal, diasAtras: Int, categoria: String? = nil, fixa: Bool = false) -> ComprasHabituais.Registo {
        .init(
            titulo: titulo, descricao: titulo, loja: titulo, valor: valor, tipo: .despesa,
            nomeDaCategoria: categoria,
            data: calendario.date(byAdding: .day, value: -diasAtras, to: hoje)!,
            eContaFixa: fixa
        )
    }

    @Test("Três vezes igual em dois meses é uma compra habitual")
    func tresVezes() {
        let habituais = ComprasHabituais.calcular([
            registo("Café", 0.8, diasAtras: 1, categoria: "Restauração"),
            registo("cafe", 0.8, diasAtras: 3),
            registo("Café", 0.8, diasAtras: 9),
            registo("Pão", 1.2, diasAtras: 2),
            registo("Pão", 1.2, diasAtras: 5),
        ], hoje: hoje, calendario: calendario)
        #expect(habituais.count == 1)
        #expect(habituais.first?.titulo == "Café")
        #expect(habituais.first?.vezes == 3)
        // A categoria vem da vez mais recente.
        #expect(habituais.first?.nomeDaCategoria == "Restauração")
    }

    @Test("O mesmo sítio com outro valor não conta junto")
    func outroValor() {
        let habituais = ComprasHabituais.calcular([
            registo("Café", 0.8, diasAtras: 1),
            registo("Café", 0.9, diasAtras: 2),
            registo("Café", 0.8, diasAtras: 3),
        ], hoje: hoje, calendario: calendario)
        #expect(habituais.isEmpty)
    }

    @Test("Contas fixas e compras antigas ficam de fora; no máximo quatro, as mais frequentes primeiro")
    func filtroEOrdem() {
        var registos = (1...3).map { registo("Netflix", 13.99, diasAtras: $0 * 10, fixa: true) }
        registos += (1...3).map { registo("Velho", 5, diasAtras: 70 + $0) }
        registos += (1...5).map { registo("Passe", 40, diasAtras: $0) }
        for nome in ["A", "B", "C", "D"] {
            registos += (1...3).map { registo(nome, 2, diasAtras: $0 + 1) }
        }
        let habituais = ComprasHabituais.calcular(registos, hoje: hoje, calendario: calendario)
        #expect(habituais.count == 4)
        #expect(habituais.first?.titulo == "Passe")
        #expect(!habituais.contains { $0.titulo == "Netflix" || $0.titulo == "Velho" })
    }

    @Test("A chave ignora maiúsculas, acentos e espaços a mais")
    func chave() {
        #expect(ComprasHabituais.chave(titulo: "Café  da esquina", valor: 0.8, tipo: .despesa)
            == ComprasHabituais.chave(titulo: "cafe da Esquina", valor: 0.80, tipo: .despesa))
    }
}

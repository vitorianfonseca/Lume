import Foundation
import Testing
@testable import Lume

@Suite("Lumi: repartir o dinheiro que entra a meio do mês")
struct RepartidorDeExtraTests {
    private let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()
    private var hoje: Date { calendario.date(from: DateComponents(year: 2026, month: 10, day: 15, hour: 12))! }

    private func eur(_ texto: String) -> Decimal {
        Decimal(string: texto, locale: Locale(identifier: "en_US_POSIX"))!
    }

    private func soma(_ partes: [RepartidorDeExtra.Parte]) -> Decimal {
        partes.reduce(.zero) { $0 + $1.valor }
    }

    @Test("Primeiro tapa a categoria que passou do limite")
    func tapaExcesso() {
        let partes = RepartidorDeExtra.propor(
            valor: 10,
            categorias: [
                .init(nome: "Restauração", base: 60, limite: 60, gasto: eur("63.60")),
                .init(nome: "Lazer", base: 40, limite: 40, gasto: 5),
            ],
            metas: [], hoje: hoje, calendario: calendario
        )
        let restauracao = partes.first { $0.destino == .categoria("Restauração") }
        #expect(restauracao?.valor ?? 0 >= eur("3.60"))
        #expect(restauracao?.motivo == .tapaExcesso(eur("3.60")))
        #expect(soma(partes) == 10)
    }

    @Test("Uma categoria quase no limite não leva o dinheiro todo")
    func quaseNoLimiteNaoLevaTudo() {
        let partes = RepartidorDeExtra.propor(
            valor: 10,
            categorias: [
                .init(nome: "Supermercado", base: 250, limite: 250, gasto: 240),
                .init(nome: "Lazer", base: 100, limite: 100, gasto: 10),
            ],
            metas: [], hoje: hoje, calendario: calendario
        )
        #expect(partes.first { $0.destino == .categoria("Supermercado") }?.motivo == .quaseNoLimite)
        #expect((partes.first { $0.destino == .categoria("Lazer") }?.valor ?? 0) > 0)
        #expect(soma(partes) == 10)
    }

    @Test("O resto vai no máximo para as três categorias com mais plano, não aos cêntimos por todas")
    func noMaximoTres() {
        let categorias = (1...8).map { RepartidorDeExtra.CategoriaDoMes(nome: "C\($0)", base: Decimal($0 * 10), limite: Decimal($0 * 10), gasto: 0) }
        let partes = RepartidorDeExtra.propor(valor: 10, categorias: categorias, metas: [], hoje: hoje, calendario: calendario)
        #expect(Set(partes.map(\.destino)) == [.categoria("C8"), .categoria("C7"), .categoria("C6")])
        #expect(soma(partes) == 10)
    }

    @Test("Partes com motivos diferentes não se juntam com o motivo errado")
    func motivosSeparados() {
        let partes = RepartidorDeExtra.propor(
            valor: 20,
            categorias: [.init(nome: "Restauração", base: 100, limite: 100, gasto: 108)],
            metas: [], hoje: hoje, calendario: calendario
        )
        let excesso = partes.first { $0.motivo == .tapaExcesso(8) }
        #expect(excesso?.valor == 8)
        #expect(partes.first { $0.motivo == .proporcao }?.valor == 12)
        #expect(soma(partes) == 20)
    }

    @Test("Sem limites nem metas, tudo fica de folga")
    func tudoFolga() {
        let partes = RepartidorDeExtra.propor(valor: 10, categorias: [], metas: [], hoje: hoje, calendario: calendario)
        #expect(partes == [.init(destino: .folga, valor: 10, motivo: .folga)])
    }

    @Test("Valores pequenos com cêntimos somam exatamente o total")
    func centimos() {
        let partes = RepartidorDeExtra.propor(
            valor: eur("0.50"),
            categorias: [
                .init(nome: "A", base: 100, limite: 100, gasto: 0),
                .init(nome: "B", base: 100, limite: 100, gasto: 0),
                .init(nome: "C", base: 100, limite: 100, gasto: 0),
            ],
            metas: [], hoje: hoje, calendario: calendario
        )
        #expect(soma(partes) == eur("0.50"))
        #expect(partes.allSatisfy { $0.valor > 0 })
    }

    @Test("O resto segue a proporção da divisão do início do mês")
    func proporcao() {
        let partes = RepartidorDeExtra.propor(
            valor: 9,
            categorias: [
                .init(nome: "Casa", base: 200, limite: 200, gasto: 10),
                .init(nome: "Lazer", base: 100, limite: 100, gasto: 10),
            ],
            metas: [], hoje: hoje, calendario: calendario
        )
        #expect(partes.first { $0.destino == .categoria("Casa") }?.valor == 6)
        #expect(partes.first { $0.destino == .categoria("Lazer") }?.valor == 3)
    }

    @Test("Uma meta com prazo recebe parte, até metade do que sobra")
    func metaComPrazo() {
        let id = UUID()
        let prazo = calendario.date(from: DateComponents(year: 2027, month: 3, day: 15))!
        let partes = RepartidorDeExtra.propor(
            valor: 10, categorias: [],
            metas: [.init(id: id, nome: "Férias", alvo: 300, poupado: 200, prazo: prazo)],
            hoje: hoje, calendario: calendario
        )
        #expect(partes.first { $0.destino == .meta(id, "Férias") }?.valor == 5)
        #expect(partes.first { $0.destino == .folga }?.valor == 5)
    }
}

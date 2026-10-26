import Foundation

nonisolated struct DividaParaPlano: Sendable {
    let id: UUID
    let saldo: Decimal
    /// TAN anual, em fração (0,2 = 20%).
    let taxaAnual: Decimal
    let prestacao: Decimal
}

nonisolated enum MetodoDeDividas: String, CaseIterable, Sendable {
    /// Primeiro a dívida mais pequena — vitórias rápidas.
    case bolaDeNeve
    /// Primeiro a taxa mais alta — menos juros.
    case avalanche

    var titulo: String {
        switch self {
        case .bolaDeNeve: String(localized: "Bola de neve")
        case .avalanche: String(localized: "Avalanche")
        }
    }
}

/// Um plano para sair das dívidas: todos os meses paga-se cada prestação, e
/// o extra (mais as prestações das dívidas já pagas) vai para a dívida
/// escolhida pelo método.
nonisolated enum PlanoDeDividas {
    static let limiteDeMeses = 600

    static func simular(
        _ dividas: [DividaParaPlano],
        extraMensal: Decimal,
        metodo: MetodoDeDividas,
        inicio: Date,
        calendario: Calendar
    ) -> (meses: Int, jurosTotais: Decimal, dataLivre: Date)? {
        let ordenadas = switch metodo {
        case .bolaDeNeve: dividas.sorted { $0.saldo < $1.saldo }
        case .avalanche: dividas.sorted { $0.taxaAnual > $1.taxaAnual }
        }
        var saldos = ordenadas.map(\.saldo)
        let orcamento = ordenadas.reduce(extraMensal) { $0 + $1.prestacao }
        var juros = Decimal.zero
        var meses = 0

        while saldos.contains(where: { $0 > 0 }) {
            let totalAntes = saldos.reduce(0, +)
            for i in saldos.indices where saldos[i] > 0 {
                let doMes = Arredondar.centimos(saldos[i] * ordenadas[i].taxaAnual / 12)
                juros += doMes
                saldos[i] += doMes
            }
            var disponivel = orcamento
            for i in saldos.indices where saldos[i] > 0 {
                let pago = min(ordenadas[i].prestacao, saldos[i], disponivel)
                saldos[i] -= pago
                disponivel -= pago
            }
            for i in saldos.indices where saldos[i] > 0 && disponivel > 0 {
                let pago = min(saldos[i], disponivel)
                saldos[i] -= pago
                disponivel -= pago
            }
            meses += 1
            // Se a dívida total não desce, nunca se sai dela.
            if saldos.reduce(0, +) >= totalAntes || meses > limiteDeMeses { return nil }
        }
        let dataLivre = calendario.date(byAdding: .month, value: meses, to: inicio) ?? inicio
        return (meses, juros, dataLivre)
    }

    /// Quanto custa, a mais, pagar uma compra às prestações.
    static func custoReal(preco: Decimal, prestacao: Decimal, numero: Int) -> (total: Decimal, extra: Decimal) {
        let total = Arredondar.centimos(prestacao * Decimal(numero))
        return (total, total - preco)
    }
}

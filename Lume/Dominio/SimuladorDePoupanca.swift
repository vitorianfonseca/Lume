import Foundation

/// "Quanto tenho de pôr de parte por mês para ter X daqui a N meses?"
/// Depósitos no fim de cada mês, juros compostos mensais à taxa anual
/// nominal dada. Com taxa 0 é só dividir.
nonisolated enum SimuladorDePoupanca {
    struct Resultado: Equatable {
        /// O que se põe de parte por mês, arredondado ao cêntimo para cima.
        var porMes: Decimal
        var meses: Int
        /// Do teu bolso: o que já tens mais os depósitos todos.
        var doTeuBolso: Decimal
        /// O que os juros juntam até ao fim.
        var juros: Decimal
    }

    /// `nil` quando não há meses, ou quando o que já tens chega sozinho.
    static func calcular(objetivo: Decimal, jaTens: Decimal = .zero, meses: Int, taxaAnual: Decimal = .zero) -> Resultado? {
        guard meses > 0, objetivo > .zero else { return nil }
        let alvo = (objetivo as NSDecimalNumber).doubleValue
        let inicial = (max(jaTens, .zero) as NSDecimalNumber).doubleValue
        let r = (taxaAnual as NSDecimalNumber).doubleValue / 12
        let n = Double(meses)
        let crescimento = pow(1 + r, n)
        let falta = alvo - inicial * crescimento
        guard falta > 0 else { return nil }
        let porMes = r == 0 ? falta / n : falta * r / (crescimento - 1)
        let arredondado = (porMes * 100).rounded(.up) / 100
        let porMesDecimal = Decimal(string: String(format: "%.2f", arredondado), locale: Locale(identifier: "en_US_POSIX")) ?? .zero
        let doTeuBolso = max(jaTens, .zero) + porMesDecimal * Decimal(meses)
        return Resultado(
            porMes: porMesDecimal,
            meses: meses,
            doTeuBolso: doTeuBolso,
            juros: max(objetivo - doTeuBolso, .zero).arredondadoACentimos()
        )
    }

    /// Meses entre hoje e o dia em que se faz `idade` anos.
    static func meses(ate idade: Int, nascimento: Date, hoje: Date, calendario: Calendar = .current) -> Int? {
        guard let aniversario = calendario.date(byAdding: .year, value: idade, to: nascimento) else { return nil }
        let meses = calendario.dateComponents([.month], from: hoje, to: aniversario).month ?? 0
        return meses > 0 ? meses : nil
    }
}

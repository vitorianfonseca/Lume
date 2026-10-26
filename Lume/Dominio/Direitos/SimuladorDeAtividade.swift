import Foundation

nonisolated struct EntradaDeAtividade: Sendable {
    var faturacaoAnual: Decimal
    var despesasAnuais: Decimal
    var primeiroAno: Bool
}

nonisolated struct ResultadoDeAtividade: Sendable {
    let rendimentoTributavel: Decimal
    let segurancaSocial: Decimal
    /// IRS (recibos verdes) ou IRC (sociedade).
    let irsEstimado: Decimal
    let liquido: Decimal
    /// Quanto pôr de lado por mês para os impostos e a Segurança Social.
    let reservaMensal: Decimal
    let pressupostos: [String]
}

/// "Recibos verdes ou empresa?" — uma estimativa simples, com os
/// pressupostos à vista. Todos os números vêm do pacote de país; sem eles,
/// devolve `nil` em vez de inventar.
nonisolated enum SimuladorDeAtividade {
    static func recibosVerdes(_ entrada: EntradaDeAtividade, parametros: [String: Decimal]) -> ResultadoDeAtividade? {
        guard let coeficiente = parametros["atividade.coeficienteServicos"],
              let base = parametros["ss.independente.baseIncidencia"],
              let taxaSS = parametros["ss.independente.taxa"],
              let irs = impostoPorEscaloes(entrada.faturacaoAnual * coeficiente, parametros: parametros)
        else { return nil }

        let tributavel = Arredondar.centimos(entrada.faturacaoAnual * coeficiente)
        let ss = entrada.primeiroAno ? 0 : Arredondar.centimos(entrada.faturacaoAnual * base * taxaSS)
        let liquido = entrada.faturacaoAnual - entrada.despesasAnuais - ss - irs
        return ResultadoDeAtividade(
            rendimentoTributavel: tributavel,
            segurancaSocial: ss,
            irsEstimado: irs,
            liquido: liquido,
            reservaMensal: Arredondar.centimos((ss + irs) / 12),
            pressupostos: [
                String(localized: "Regime simplificado, prestação de serviços."),
                String(localized: "Sem outros rendimentos nem deduções à coleta."),
                entrada.primeiroAno ? String(localized: "Primeiro ano de atividade: isento de Segurança Social.") : String(localized: "Segurança Social sobre o rendimento relevante."),
            ]
        )
    }

    static func sociedade(_ entrada: EntradaDeAtividade, parametros: [String: Decimal]) -> ResultadoDeAtividade? {
        guard let taxaPME = parametros["irc.taxaPME"],
              let limitePME = parametros["irc.limitePME"],
              let taxaNormal = parametros["irc.taxaNormal"]
        else { return nil }

        let lucro = max(0, entrada.faturacaoAnual - entrada.despesasAnuais)
        let irc = Arredondar.centimos(min(lucro, limitePME) * taxaPME + max(0, lucro - limitePME) * taxaNormal)
        return ResultadoDeAtividade(
            rendimentoTributavel: lucro,
            segurancaSocial: 0,
            irsEstimado: irc,
            liquido: lucro - irc,
            reservaMensal: Arredondar.centimos(irc / 12),
            pressupostos: [
                String(localized: "Lucro = faturação − despesas, com IRC de PME."),
                String(localized: "Não inclui o salário do gerente, os dividendos nem a contabilidade organizada (obrigatória)."),
            ]
        )
    }

    /// IRS progressivo pelos escalões `irs.escalao.N.limite` / `.taxa`. O
    /// último escalão não tem limite.
    static func impostoPorEscaloes(_ rendimento: Decimal, parametros: [String: Decimal]) -> Decimal? {
        var imposto = Decimal.zero
        var anterior = Decimal.zero
        var n = 1
        while let taxa = parametros["irs.escalao.\(n).taxa"] {
            let limite = parametros["irs.escalao.\(n).limite"]
            let topo = limite.map { min(rendimento, $0) } ?? rendimento
            if topo > anterior { imposto += (topo - anterior) * taxa }
            guard let limite, rendimento > limite else { return Arredondar.centimos(imposto) }
            anterior = limite
            n += 1
        }
        return n == 1 ? nil : Arredondar.centimos(imposto)
    }
}

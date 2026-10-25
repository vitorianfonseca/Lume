import Foundation

nonisolated enum TipoDeDeducao: String, Codable, CaseIterable, Identifiable, Sendable {
    case saude, educacao, rendas, gerais, ivaFatura, ppr

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .saude: "Saúde"
        case .educacao: "Educação"
        case .rendas: "Rendas da casa"
        case .gerais: "Despesas gerais familiares"
        case .ivaFatura: "IVA por exigir fatura"
        case .ppr: "PPR"
        }
    }

    var simbolo: String {
        switch self {
        case .saude: "cross.case"
        case .educacao: "graduationcap"
        case .rendas: "house"
        case .gerais: "cart"
        case .ivaFatura: "receipt"
        case .ppr: "leaf"
        }
    }
}

nonisolated struct DespesaParaIRS: Sendable {
    let tipo: TipoDeDeducao
    let valor: Decimal
    let data: Date
}

nonisolated struct LinhaDeDeducao: Identifiable, Hashable, Sendable {
    let tipo: TipoDeDeducao
    let despesa: Decimal
    let deducao: Decimal
    let teto: Decimal?
    let faltaParaOTeto: Decimal?

    var id: TipoDeDeducao { tipo }
}

/// As deduções do ano, calculadas a partir dos movimentos das categorias
/// ligadas ao IRS. Taxas e tetos vêm do pacote de país: sem eles, o tipo
/// não aparece — nunca se inventa um número.
nonisolated enum DeducoesDoIRS {
    static func calcular(
        _ despesas: [DespesaParaIRS],
        ano: Int,
        parametros: [String: Decimal],
        calendario: Calendar
    ) -> [LinhaDeDeducao] {
        let doAno = despesas.filter { calendario.component(.year, from: $0.data) == ano }
        return TipoDeDeducao.allCases.compactMap { tipo in
            guard let taxa = parametros["irs.\(tipo.rawValue).taxa"], taxa > 0 else { return nil }
            let total = doAno.filter { $0.tipo == tipo }.reduce(Decimal.zero) { $0 + $1.valor }
            guard total > 0 else { return nil }

            let teto = parametros["irs.\(tipo.rawValue).teto"]
            var deducao = arredondar(total * taxa)
            var falta: Decimal?
            if let teto {
                deducao = min(deducao, teto)
                falta = max(0, arredondar(teto / taxa - total))
            }
            return LinhaDeDeducao(tipo: tipo, despesa: total, deducao: deducao, teto: teto, faltaParaOTeto: falta)
        }
    }

    /// Uma sugestão para ligar uma categoria ao IRS, pelo nome.
    static func sugestao(paraCategoria nome: String) -> TipoDeDeducao? {
        let normalizado = nome.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_PT"))
        switch normalizado {
        case "saude", "farmacia": return .saude
        case "educacao", "propinas", "escola": return .educacao
        case "renda", "rendas": return .rendas
        case "restauracao", "restaurantes", "cabeleireiro", "ginasio", "veterinario", "oficina": return .ivaFatura
        default: return nil
        }
    }

    private static func arredondar(_ valor: Decimal) -> Decimal {
        var entrada = valor
        var resultado = Decimal()
        NSDecimalRound(&resultado, &entrada, 2, .plain)
        return resultado
    }
}

import Foundation

nonisolated enum TipoDeDeducao: String, Codable, CaseIterable, Identifiable, Sendable {
    case saude, educacao, rendas, gerais, ivaFatura, ppr

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .saude: String(localized: "Saúde")
        case .educacao: String(localized: "Educação")
        case .rendas: String(localized: "Rendas da casa")
        case .gerais: String(localized: "Despesas gerais familiares")
        case .ivaFatura: String(localized: "IVA por exigir fatura")
        case .ppr: String(localized: "PPR")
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
        calendario: Calendar,
        idade: Int? = nil
    ) -> [LinhaDeDeducao] {
        let doAno = despesas.filter { calendario.component(.year, from: $0.data) == ano }
        return TipoDeDeducao.allCases.compactMap { tipo in
            guard let taxa = parametros["irs.\(tipo.rawValue).taxa"], taxa > 0 else { return nil }
            let total = doAno.filter { $0.tipo == tipo }.reduce(Decimal.zero) { $0 + $1.valor }
            guard total > 0 else { return nil }

            let teto = Self.teto(tipo, parametros: parametros, idade: idade)
            var deducao = Arredondar.centimos(total * taxa)
            var falta: Decimal?
            if let teto {
                deducao = min(deducao, teto)
                falta = max(0, Arredondar.centimos(teto / taxa - total))
            }
            return LinhaDeDeducao(tipo: tipo, despesa: total, deducao: deducao, teto: teto, faltaParaOTeto: falta)
        }
    }

    /// O teto de um tipo. O do PPR depende da idade (EBF, art. 21.º):
    /// abaixo dos 35, até aos 50, e depois. Sem idade, fica o geral (o mais
    /// baixo), para não prometer de mais.
    static func teto(_ tipo: TipoDeDeducao, parametros: [String: Decimal], idade: Int?) -> Decimal? {
        let base = "irs.\(tipo.rawValue).teto"
        if tipo == .ppr, let idade {
            if idade < 35, let valor = parametros["\(base).menos35"] { return valor }
            if idade <= 50, let valor = parametros["\(base).ate50"] { return valor }
        }
        return parametros[base]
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
}

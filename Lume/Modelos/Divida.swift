import Foundation
import SwiftData

nonisolated enum TipoDeDivida: String, Codable, CaseIterable, Identifiable, Sendable {
    case credito, cartao, fracionado, habitacao, outro

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .credito: String(localized: "Crédito pessoal")
        case .cartao: String(localized: "Cartão de crédito")
        case .fracionado: String(localized: "Pagamento fracionado")
        case .habitacao: String(localized: "Crédito à habitação")
        case .outro: String(localized: "Outra")
        }
    }

    var simbolo: String {
        switch self {
        case .credito: "banknote"
        case .cartao: "creditcard"
        case .fracionado: "square.split.2x1"
        case .habitacao: "house"
        case .outro: "ellipsis.circle"
        }
    }
}

/// Uma dívida ou compra a prestações, para o segmento Dívidas do Planear.
@Model
final class Divida {
    var id: UUID = UUID()
    var nome: String = ""
    var tipoRaw: String = TipoDeDivida.credito.rawValue
    var saldo: Decimal = Decimal.zero
    /// TAN anual em fração (0,18 = 18%).
    var taxaAnual: Decimal = Decimal.zero
    var prestacao: Decimal = Decimal.zero
    var diaDoMes: Int = 1
    var precoOriginal: Decimal?
    var prestacoesEmFalta: Int?
    var criadaEm: Date = Date.now

    init(
        nome: String,
        tipo: TipoDeDivida,
        saldo: Decimal,
        taxaAnual: Decimal,
        prestacao: Decimal,
        diaDoMes: Int,
        precoOriginal: Decimal? = nil,
        prestacoesEmFalta: Int? = nil
    ) {
        self.nome = nome
        self.tipoRaw = tipo.rawValue
        self.saldo = saldo
        self.taxaAnual = taxaAnual
        self.prestacao = prestacao
        self.diaDoMes = diaDoMes
        self.precoOriginal = precoOriginal
        self.prestacoesEmFalta = prestacoesEmFalta
    }

    var tipo: TipoDeDivida {
        get { TipoDeDivida(rawValue: tipoRaw) ?? .outro }
        set { tipoRaw = newValue.rawValue }
    }

    var paraPlano: DividaParaPlano {
        DividaParaPlano(id: id, saldo: saldo, taxaAnual: taxaAnual, prestacao: prestacao)
    }
}

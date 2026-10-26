import Foundation
import SwiftData

@Model
final class Categoria {
    /// Estável entre dispositivos — usado na cópia de segurança para ligar relações.
    var id: UUID = UUID()
    var nome: String = ""
    var simbolo: String = "tag"
    /// Cor em hexadecimal ("C9A45A"). A conversão para `Color` vive na camada de interface,
    /// para manter os modelos sem dependência de SwiftUI.
    var corHex: String = "8A8A85"
    var orcamentoMensal: Decimal?
    var ordem: Int = 0
    /// A que dedução do IRS contam os gastos desta categoria (`TipoDeDeducao`).
    var deducaoRaw: String?

    @Relationship(deleteRule: .nullify, inverse: \Transacao.categoria)
    var transacoes: [Transacao]?

    @Relationship(deleteRule: .nullify, inverse: \Recorrente.categoria)
    var recorrentes: [Recorrente]?

    @Relationship(deleteRule: .cascade, inverse: \ReforcoDoLimite.categoria)
    var reforcosDoLimite: [ReforcoDoLimite]?

    init(
        nome: String,
        simbolo: String,
        corHex: String,
        orcamentoMensal: Decimal? = nil,
        ordem: Int = 0
    ) {
        self.id = UUID()
        self.nome = nome
        self.simbolo = simbolo
        self.corHex = corHex
        self.orcamentoMensal = orcamentoMensal
        self.ordem = ordem
    }
}

extension Categoria {
    var deducao: TipoDeDeducao? {
        get { deducaoRaw.flatMap(TipoDeDeducao.init(rawValue:)) }
        set { deducaoRaw = newValue?.rawValue }
    }
}

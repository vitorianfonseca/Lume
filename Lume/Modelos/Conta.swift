import Foundation
import SwiftData

nonisolated enum TipoConta: String, Codable, CaseIterable {
    case aOrdem
    case poupanca
    case dinheiro

    var nome: String {
        switch self {
        case .aOrdem: String(localized: "À ordem")
        case .poupanca: String(localized: "Poupança")
        case .dinheiro: String(localized: "Dinheiro")
        }
    }
}

@Model
final class Conta {
    /// Estável entre dispositivos — usado na cópia de segurança para ligar relações.
    var id: UUID = UUID()
    var nome: String = ""
    var tipoRaw: String = TipoConta.aOrdem.rawValue
    var saldoInicial: Decimal = Decimal.zero
    /// A conta usada por defeito nos novos registos.
    var principal: Bool = false
    /// O desenho escolhido (`DesenhoDoCartao`); vazio nas contas antigas.
    var desenhoRaw: String = ""

    @Relationship(deleteRule: .nullify, inverse: \Transacao.conta)
    var transacoes: [Transacao]?

    /// O CloudKit exige o inverso de todas as relações.
    @Relationship(deleteRule: .nullify, inverse: \CartaoDaCarteira.conta)
    var cartoesDaCarteira: [CartaoDaCarteira]?

    var desenho: DesenhoDoCartao {
        get { DesenhoDoCartao(rawValue: desenhoRaw) ?? .predefinido(nome: nome, principal: principal) }
        set { desenhoRaw = newValue.rawValue }
    }

    var tipo: TipoConta {
        get { TipoConta(rawValue: tipoRaw) ?? .aOrdem }
        set { tipoRaw = newValue.rawValue }
    }

    /// O saldo atual é sempre derivado das transações — nunca é guardado,
    /// para não existir estado que possa dessincronizar.
    var saldoAtual: Decimal {
        (transacoes ?? []).reduce(saldoInicial) { saldo, transacao in
            transacao.tipo == .receita ? saldo + transacao.valor : saldo - transacao.valor
        }
    }

    init(nome: String, tipo: TipoConta = .aOrdem, saldoInicial: Decimal = .zero, principal: Bool = false) {
        self.id = UUID()
        self.nome = nome
        self.tipoRaw = tipo.rawValue
        self.saldoInicial = saldoInicial
        self.principal = principal
    }
}

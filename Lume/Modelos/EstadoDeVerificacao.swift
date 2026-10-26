import Foundation
import SwiftData

nonisolated enum EstadoDaVerificacao: String, Codable, CaseIterable, Sendable {
    case porVer, feito, naoSeAplica

    var titulo: String {
        switch self {
        case .porVer: String(localized: "Por ver")
        case .feito: String(localized: "Feito")
        case .naoSeAplica: String(localized: "Não se aplica")
        }
    }
}

/// O que a pessoa marcou numa verificação do Recupera.
@Model
final class EstadoDeVerificacao {
    var idDaVerificacao: String = ""
    var estadoRaw: String = EstadoDaVerificacao.porVer.rawValue
    var atualizadoEm: Date = Date.now

    init(idDaVerificacao: String, estado: EstadoDaVerificacao) {
        self.idDaVerificacao = idDaVerificacao
        self.estadoRaw = estado.rawValue
    }

    var estado: EstadoDaVerificacao {
        get { EstadoDaVerificacao(rawValue: estadoRaw) ?? .porVer }
        set {
            estadoRaw = newValue.rawValue
            atualizadoEm = .now
        }
    }
}

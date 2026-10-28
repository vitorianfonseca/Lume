import Foundation

/// Depois de quanto tempo em segundo plano a Lume volta a pedir Face ID.
nonisolated enum AtrasoDoBloqueio: Int, CaseIterable, Identifiable, Codable {
    case imediato = 0
    case umMinuto = 60
    case cincoMinutos = 300

    var id: Int { rawValue }

    /// Frase completa, para contexto (VoiceOver, texto corrido).
    var nome: String {
        switch self {
        case .imediato: String(localized: "Imediatamente")
        case .umMinuto: String(localized: "Depois de 1 minuto")
        case .cincoMinutos: String(localized: "Depois de 5 minutos")
        }
    }

    /// Curto, para caber no seletor segmentado — "PEDIR OUTRA VEZ" já dá o contexto.
    var nomeCurto: String {
        switch self {
        case .imediato: String(localized: "Imediato")
        case .umMinuto: String(localized: "1 min")
        case .cincoMinutos: String(localized: "5 min")
        }
    }
}

/// Decide se a Lume deve voltar a pedir autenticação depois de ter estado
/// em segundo plano — pura, sem tocar no relógio do sistema nem em UI, para
/// se poder testar com datas fixas.
nonisolated enum TemporizadorDeBloqueio {
    static func deveBloquear(desde ultimaVezAtivo: Date, agora: Date, atraso: AtrasoDoBloqueio) -> Bool {
        agora.timeIntervalSince(ultimaVezAtivo) >= Double(atraso.rawValue)
    }

    /// O ecrã de bloqueio já mostra "A confirmar…" mas o Face ID ainda não
    /// foi pedido (no arranque a frio a cena pode nascer `.inactive`, e o
    /// pedido inicial fica por fazer) — ao ficar ativa, pede-se agora.
    static func devePedirAoAtivar(bloqueioAtivo: Bool, autenticado: Bool, aEsperar: Bool, pedidoEmCurso: Bool) -> Bool {
        bloqueioAtivo && !autenticado && aEsperar && !pedidoEmCurso
    }
}

import Foundation

nonisolated enum TipoDeAviso: Sendable {
    case prazo, recuperar, novidade
}

nonisolated struct AvisoParaTi: Identifiable, Hashable, Sendable {
    let id: String
    let tipo: TipoDeAviso
    let titulo: String
    let detalhe: String
    let destino: TemaDoDescobrir
    /// O dinheiro em jogo, quando há: vai à direita, em destaque.
    var valor: Decimal? = nil
}

/// Os 1 a 3 avisos mais importantes de hoje, para o cartão "Para ti" do
/// Resumo: primeiro o que tem prazo, depois o que é novo, depois o
/// dinheiro que pode estar à espera.
nonisolated enum ParaTi {
    static func escolher(
        prazos: [PrazoMarcado],
        verificacoesPorVer: [Verificacao],
        novidades: [ResultadoDeDireito],
        maximo: Int = 3
    ) -> [AvisoParaTi] {
        let ordenados = prazos.sorted { $0.diasAte < $1.diasAte }
        let perto = ordenados.filter { $0.diasAte <= 14 }.map(aviso)
        let longe = ordenados.filter { $0.diasAte > 14 }.map(aviso)

        let novos = novidades.map {
            AvisoParaTi(id: "direito-\($0.direito.id)", tipo: .novidade, titulo: $0.direito.titulo,
                        detalhe: String(localized: "Podes ter direito a isto."), destino: .apoios)
        }

        let recuperar = verificacoesPorVer
            .filter { $0.estado == .confirmada && $0.valorPossivel != nil }
            .sorted { ($0.valorPossivel?.maximo ?? 0) > ($1.valorPossivel?.maximo ?? 0) }
            .map {
                AvisoParaTi(id: "verificacao-\($0.id)", tipo: .recuperar, titulo: $0.titulo,
                            detalhe: String(localized: "Para recuperar"),
                            destino: .recupera, valor: $0.valorPossivel?.maximo)
            }

        return Array((perto + novos + recuperar + longe).prefix(maximo))
    }

    private static func aviso(_ marcado: PrazoMarcado) -> AvisoParaTi {
        let quando = switch marcado.diasAte {
        case 0: String(localized: "Hoje")
        case 1: String(localized: "Amanhã")
        default: String(localized: "Daqui a \(marcado.diasAte) dias")
        }
        return AvisoParaTi(id: "prazo-\(marcado.prazo.id)", tipo: .prazo, titulo: marcado.prazo.titulo,
                           detalhe: "\(quando) · \(marcado.prazo.detalhe)", destino: marcado.prazo.tema)
    }
}

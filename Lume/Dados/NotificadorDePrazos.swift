import Foundation
import UserNotifications

/// Avisa dos prazos do Descobrir 7 dias antes e no próprio dia, às 10h.
/// Reagenda tudo do zero a cada chamada, como o `NotificadorDeGarantias`.
/// (O fim das fidelizações já é avisado pelo `NotificadorDeRecorrentes`.)
@MainActor
enum NotificadorDePrazos {
    private static let prefixo = "prazo-"

    /// Os prazos que merecem aviso: só os de regras ainda válidas — uma
    /// regra fora de validade pode ter mudado de data.
    nonisolated static func aAvisar(_ prazos: [PrazoMarcado], hoje: Date, calendario: Calendar) -> [PrazoMarcado] {
        prazos.filter { !$0.prazo.aRever(hoje: hoje, calendario: calendario) }
    }

    static func agendar(_ prazos: [PrazoMarcado]) async {
        let centro = UNUserNotificationCenter.current()
        guard await centro.autorizadoSemPerguntar() else { return }
        await limpar(prefixo, em: centro)

        let calendario = Calendar.current
        let limite = calendario.date(byAdding: .day, value: 60, to: .now) ?? .now
        for marcado in aAvisar(prazos, hoje: .now, calendario: calendario) where marcado.data <= limite {
            for (antecedencia, sufixo) in [(7, "semana"), (0, "dia")] {
                guard let dia = calendario.date(byAdding: .day, value: -antecedencia, to: marcado.data) else { continue }
                var componentes = calendario.dateComponents([.year, .month, .day], from: dia)
                componentes.hour = 10
                guard let quando = calendario.date(from: componentes), quando > .now else { continue }

                let conteudo = UNMutableNotificationContent()
                conteudo.title = antecedencia == 0 ? String(localized: "Hoje: \(marcado.prazo.titulo)") : String(localized: "Daqui a uma semana: \(marcado.prazo.titulo)")
                conteudo.body = marcado.prazo.detalhe
                conteudo.sound = .default
                try? await centro.add(UNNotificationRequest(
                    identifier: "\(prefixo)\(marcado.prazo.id)-\(sufixo)",
                    content: conteudo,
                    trigger: UNCalendarNotificationTrigger(dateMatching: componentes, repeats: false)
                ))
            }
        }
    }

    private static func limpar(_ prefixo: String, em centro: UNUserNotificationCenter) async {
        let pendentes = await centro.pendingNotificationRequests()
        centro.removePendingNotificationRequests(withIdentifiers: pendentes.map(\.identifier).filter { $0.hasPrefix(prefixo) })
    }
}

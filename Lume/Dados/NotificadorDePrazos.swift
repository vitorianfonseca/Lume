import Foundation
import UserNotifications

/// Avisa dos prazos do Descobrir 7 dias antes e no próprio dia, às 10h, e
/// do fim das fidelizações 30 dias antes. Reagenda tudo do zero a cada
/// chamada, como o `NotificadorDeGarantias`.
@MainActor
enum NotificadorDePrazos {
    private static let prefixo = "prazo-"
    private static let prefixoDeFidelizacao = "fidelizacao-"

    static func agendar(_ prazos: [PrazoMarcado]) async {
        let centro = UNUserNotificationCenter.current()
        guard (try? await centro.requestAuthorization(options: [.alert, .sound])) == true else { return }
        await limpar(prefixo, em: centro)

        let calendario = Calendar.current
        let limite = calendario.date(byAdding: .day, value: 60, to: .now) ?? .now
        for marcado in prazos where marcado.data <= limite {
            for (antecedencia, sufixo) in [(7, "semana"), (0, "dia")] {
                guard let dia = calendario.date(byAdding: .day, value: -antecedencia, to: marcado.data) else { continue }
                var componentes = calendario.dateComponents([.year, .month, .day], from: dia)
                componentes.hour = 10
                guard let quando = calendario.date(from: componentes), quando > .now else { continue }

                let conteudo = UNMutableNotificationContent()
                conteudo.title = antecedencia == 0 ? "Hoje: \(marcado.prazo.titulo)" : "Daqui a uma semana: \(marcado.prazo.titulo)"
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

    static func agendarFidelizacoes(_ itens: [(nome: String, fim: Date)]) async {
        let centro = UNUserNotificationCenter.current()
        guard (try? await centro.requestAuthorization(options: [.alert, .sound])) == true else { return }
        await limpar(prefixoDeFidelizacao, em: centro)

        let calendario = Calendar.current
        for (indice, item) in itens.enumerated() {
            guard let aviso = calendario.date(byAdding: .day, value: -30, to: item.fim), aviso > .now else { continue }
            var componentes = calendario.dateComponents([.year, .month, .day], from: aviso)
            componentes.hour = 10
            let conteudo = UNMutableNotificationContent()
            conteudo.title = "Fidelização a acabar"
            conteudo.body = "A fidelização de \(item.nome) acaba dentro de 30 dias — boa altura para comparar e negociar."
            conteudo.sound = .default
            try? await centro.add(UNNotificationRequest(
                identifier: "\(prefixoDeFidelizacao)\(indice)",
                content: conteudo,
                trigger: UNCalendarNotificationTrigger(dateMatching: componentes, repeats: false)
            ))
        }
    }

    private static func limpar(_ prefixo: String, em centro: UNUserNotificationCenter) async {
        let pendentes = await centro.pendingNotificationRequests()
        centro.removePendingNotificationRequests(withIdentifiers: pendentes.map(\.identifier).filter { $0.hasPrefix(prefixo) })
    }
}

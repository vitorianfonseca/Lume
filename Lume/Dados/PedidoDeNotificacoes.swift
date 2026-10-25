import Foundation
import UserNotifications

extension UNUserNotificationCenter {
    /// O pedido de autorização de todos os notificadores. Em Debug,
    /// "-semNotificacoes" salta-o — o alerta do sistema tapava as capturas.
    nonisolated func pedirAutorizacao() async -> Bool {
        #if DEBUG
        if CommandLine.arguments.contains("-semNotificacoes") { return false }
        #endif
        return (try? await requestAuthorization(options: [.alert, .sound])) ?? false
    }
}

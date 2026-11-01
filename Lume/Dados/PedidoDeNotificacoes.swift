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

    /// Para os agendamentos feitos ao abrir a app: só diz se já há
    /// autorização, sem perguntar. Quem disse "Agora não" nas boas-vindas
    /// não volta a ver o pedido a cada arranque.
    nonisolated func autorizadoSemPerguntar() async -> Bool {
        let estado = await notificationSettings().authorizationStatus
        return estado == .authorized || estado == .provisional || estado == .ephemeral
    }
}

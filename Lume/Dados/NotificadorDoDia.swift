import Foundation
import UserNotifications

/// Todas as manhãs, às 8h: "Hoje podes gastar 23,40 €". O número é o do
/// Resumo. Como a app não corre de madrugada, agenda já os próximos 7 dias,
/// cada um com o valor que terá se nada mais for gasto — e volta a agendar
/// sempre que o número do Resumo muda. Para lá do fim do mês não se sabe o
/// número, e a notificação diz só para abrir a app.
@MainActor
enum NotificadorDoDia {
    /// Perfil → Notificações. Ligado por omissão.
    static let chaveDaPreferencia = "avisoDiarioDoQuantoPossoGastar"
    nonisolated static let hora = 8
    nonisolated static let diasAgendados = 7
    private static let prefixo = "quanto-posso-gastar-"

    nonisolated struct Aviso: Equatable {
        var disparo: Date
        /// `nil` num mês que ainda não começou.
        var valor: Decimal?
    }

    /// As manhãs dos próximos dias e o número de cada uma, se nada mais for
    /// gasto: o disponível do mês repartido pelos dias que faltarem.
    nonisolated static func planear(
        disponivelAgora: Decimal,
        diasRestantes: Int,
        hoje: Date,
        calendario: Calendar = .current
    ) -> [Aviso] {
        let inicio = calendario.startOfDay(for: hoje)
        return (0..<diasAgendados).compactMap { avanco in
            guard let dia = calendario.date(byAdding: .day, value: avanco, to: inicio),
                  let disparo = calendario.date(bySettingHour: hora, minute: 0, second: 0, of: dia),
                  disparo > hoje
            else { return nil }
            let mesmoMes = calendario.isDate(dia, equalTo: hoje, toGranularity: .month)
            let faltam = diasRestantes - avanco
            guard mesmoMes, faltam > 0 else { return Aviso(disparo: disparo, valor: nil) }
            return Aviso(disparo: disparo, valor: (disponivelAgora / Decimal(faltam)).arredondadoACentimos())
        }
    }

    /// `dia` nil (sem rendimento) ou a preferência desligada: tira os avisos.
    static func agendar(_ dia: CalculadoraDoDia.Dia?, esconderValores: Bool, hoje: Date = .now) async {
        let centro = UNUserNotificationCenter.current()
        let identificadores = (0..<diasAgendados).map { "\(prefixo)\($0)" }
        centro.removePendingNotificationRequests(withIdentifiers: identificadores)

        let ligado = UserDefaults.standard.object(forKey: chaveDaPreferencia) as? Bool ?? true
        guard ligado, let dia, await centro.autorizadoSemPerguntar() else { return }

        let avisos = planear(disponivelAgora: dia.disponivelAgora, diasRestantes: dia.diasRestantes, hoje: hoje)
        for (indice, aviso) in avisos.enumerated() {
            let conteudo = UNMutableNotificationContent()
            (conteudo.title, conteudo.body) = textos(aviso.valor, esconderValores: esconderValores)
            conteudo.sound = .default
            let componentes = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: aviso.disparo)
            let pedido = UNNotificationRequest(
                identifier: identificadores[indice],
                content: conteudo,
                trigger: UNCalendarNotificationTrigger(dateMatching: componentes, repeats: false)
            )
            try? await centro.add(pedido)
        }
    }

    /// Com "Esconder valores", o ecrã bloqueado não mostra o número.
    private static func textos(_ valor: Decimal?, esconderValores: Bool) -> (String, String) {
        guard let valor, !esconderValores else {
            return (String(localized: "Bom dia"), String(localized: "Vê quanto podes gastar hoje."))
        }
        guard valor > .zero else {
            return (String(localized: "Hoje, o ideal é não gastar"), String(localized: "O mês já passou do previsto."))
        }
        return (
            String(localized: "Hoje podes gastar \(FormatadorDeMoeda.texto(valor))"),
            String(localized: "Para o mês acabar dentro do previsto.")
        )
    }
}

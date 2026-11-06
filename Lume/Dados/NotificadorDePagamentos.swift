import Foundation
import SwiftData
import UIKit
import UserNotifications

/// As notificações do registo automático via Apple Pay: confirma o que
/// ficou guardado, avisa quando não há como ler o valor, e permite anular
/// sem abrir a app.
@MainActor
enum NotificadorDePagamentos {
    static let categoriaDePagamento = "pagamento-applePay"
    static let acaoDeAnular = "anular-pagamento"
    static let acaoDeMudarCategoria = "mudar-categoria"

    /// Chamado uma vez no arranque da app — regista as ações que aparecem
    /// ao premir continuamente a notificação.
    static func registarCategorias() {
        let anular = UNNotificationAction(
            identifier: acaoDeAnular,
            title: String(localized: "Anular"),
            options: [.destructive]
        )
        let mudarCategoria = UNNotificationAction(
            identifier: acaoDeMudarCategoria,
            title: String(localized: "Mudar categoria"),
            options: [.foreground]
        )
        let categoria = UNNotificationCategory(
            identifier: categoriaDePagamento,
            actions: [mudarCategoria, anular],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([categoria])
    }

    /// `primeiro`: o primeiro pagamento que entra sozinho — a notificação
    /// diz que a configuração dos Atalhos ficou bem feita.
    static func avisarRegistado(_ transacao: Transacao, primeiro: Bool = false) async {
        guard await UNUserNotificationCenter.current().pedirAutorizacao() else { return }
        let conteudo = UNMutableNotificationContent()
        conteudo.title = primeiro ? String(localized: "Registo automático ativo") : String(localized: "Registado")
        let categoria = transacao.categoria.map { " · \($0.nome.traduzido)" } ?? ""
        let sinal = transacao.tipo == .receita ? "+" : "−"
        conteudo.body = "\(transacao.loja ?? transacao.descricao) \(sinal)\(FormatadorDeMoeda.texto(transacao.valor))\(categoria)"
        conteudo.sound = .default
        conteudo.categoryIdentifier = categoriaDePagamento
        conteudo.userInfo = [
            "id": transacao.id.uuidString,
            "loja": transacao.loja ?? transacao.descricao,
            "valor": NSDecimalNumber(decimal: transacao.valor).stringValue,
        ]
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: conteudo, trigger: nil)
        )
    }

    static func avisarValorIlegivel(comerciante: String) async {
        guard await UNUserNotificationCenter.current().pedirAutorizacao() else { return }
        let conteudo = UNMutableNotificationContent()
        conteudo.title = String(localized: "Não consegui ler o valor")
        conteudo.body = String(localized: "\(comerciante) · toca para registar à mão.")
        conteudo.sound = .default
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: conteudo, trigger: nil)
        )
    }

    static func avisarCartaoDesconhecido(nomeDoCartao: String) async {
        guard await UNUserNotificationCenter.current().pedirAutorizacao() else { return }
        let conteudo = UNMutableNotificationContent()
        conteudo.title = String(localized: "Novo cartão")
        conteudo.body = String(localized: "Associa \"\(nomeDoCartao)\" a uma conta em Perfil → Registo automático.")
        conteudo.sound = .default
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: conteudo, trigger: nil)
        )
    }
}

/// Trata os toques nas ações da notificação — "Anular" apaga o movimento
/// que acabou de ser criado; "Mudar categoria" (ou tocar na notificação)
/// abre a app com esse movimento já em edição.
@MainActor
final class GestorDeNotificacoes: NSObject, UNUserNotificationCenterDelegate {
    static let partilhado = GestorDeNotificacoes()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content.userInfo
        guard response.notification.request.content.categoryIdentifier == NotificadorDePagamentos.categoriaDePagamento else { return }
        let id = (info["id"] as? String).flatMap(UUID.init(uuidString:))

        if [NotificadorDePagamentos.acaoDeMudarCategoria, UNNotificationDefaultActionIdentifier].contains(response.actionIdentifier) {
            if let id, let ligacao = URL(string: "lume://movimento/\(id.uuidString)") {
                await UIApplication.shared.open(ligacao)
            }
            return
        }

        guard response.actionIdentifier == NotificadorDePagamentos.acaoDeAnular,
              let loja = info["loja"] as? String,
              let valorTexto = info["valor"] as? String,
              let valor = Decimal(string: valorTexto, locale: Locale(identifier: "en_US_POSIX"))
        else { return }

        let contentor = ContentorDeDados.producao()
        let contexto = contentor.mainContext
        guard let transacoes = try? contexto.fetch(FetchDescriptor<Transacao>(
            sortBy: [SortDescriptor(\.data, order: .reverse)]
        )) else { return }

        // Pelo identificador; as notificações antigas não o têm, e aí vale
        // a mais recente com a mesma loja e valor, vinda do Apple Pay.
        guard let alvo = transacoes.first(where: { $0.id == id })
            ?? transacoes.first(where: { $0.origem == .applePay && $0.loja == loja && $0.valor == valor })
        else { return }
        contexto.delete(alvo)
        try? contexto.save()
    }
}

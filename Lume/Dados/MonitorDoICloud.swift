import CloudKit
import CoreData
import Foundation
import Observation

/// Onde os dados estão guardados, conforme o degrau a que o contentor abriu.
nonisolated enum Armazenamento: Sendable {
    case iCloud, local, memoria
}

/// A conta iCloud do iPhone, simplificada.
nonisolated enum ContaICloud: Sendable {
    case disponivel, semConta, indisponivel, aVerificar
}

/// O texto do estado do iCloud no Perfil — a partir do que se sabe mesmo,
/// nunca "atualizado" escrito à mão.
nonisolated enum EstadoDoICloud {
    struct Descricao: Equatable, Sendable {
        let texto: String
        let simbolo: String
        /// Algo que a pessoa deve saber (os dados não estão a sincronizar).
        let aviso: Bool
    }

    static func descrever(
        armazenamento: Armazenamento,
        conta: ContaICloud,
        ultimaSincronizacao: Date?,
        ultimoErro: Bool,
        agora: Date,
        localidade: Locale = .current
    ) -> Descricao {
        guard armazenamento == .iCloud else {
            return Descricao(texto: String(localized: "Só neste iPhone · iCloud indisponível"), simbolo: "icloud.slash", aviso: true)
        }
        switch conta {
        case .semConta:
            return Descricao(texto: String(localized: "Sem conta iCloud · os dados ficam neste iPhone"), simbolo: "icloud.slash", aviso: true)
        case .indisponivel:
            return Descricao(texto: String(localized: "iCloud indisponível de momento"), simbolo: "exclamationmark.icloud", aviso: true)
        case .aVerificar, .disponivel:
            break
        }
        if ultimoErro {
            return Descricao(texto: String(localized: "iCloud com um erro · vai tentar de novo"), simbolo: "exclamationmark.icloud", aviso: true)
        }
        guard let ultimaSincronizacao else {
            return Descricao(texto: String(localized: "iCloud ativo · a sincronizar"), simbolo: "arrow.triangle.2.circlepath.icloud", aviso: false)
        }
        let segundos = agora.timeIntervalSince(ultimaSincronizacao)
        let quando: String
        if segundos < 60 {
            quando = String(localized: "há instantes")
        } else {
            let formatador = RelativeDateTimeFormatter()
            formatador.locale = localidade
            formatador.unitsStyle = .full
            quando = formatador.localizedString(for: ultimaSincronizacao, relativeTo: agora)
        }
        return Descricao(texto: String(localized: "iCloud atualizado · \(quando)"), simbolo: "checkmark.icloud", aviso: false)
    }

    /// "versão 1.2 (7)", a partir do Info.plist.
    static func versao(_ info: [String: Any]) -> String {
        guard let curta = info["CFBundleShortVersionString"] as? String else { return String(localized: "versão desconhecida") }
        if let compilacao = info["CFBundleVersion"] as? String { return String(localized: "versão \(curta) (\(compilacao))") }
        return String(localized: "versão \(curta)")
    }
}

/// Acompanha a conta iCloud e as sincronizações do SwiftData (que usa o
/// NSPersistentCloudKitContainer por baixo e publica cada importação e
/// exportação).
@MainActor
@Observable
final class MonitorDoICloud {
    static let partilhado = MonitorDoICloud()

    private(set) var conta: ContaICloud = .aVerificar
    private(set) var ultimaSincronizacao: Date?
    private(set) var ultimoErro = false
    private var aObservar = false

    private static let chave = "ultimaSincronizacaoICloud"

    private init() {
        let guardada = UserDefaults.standard.double(forKey: Self.chave)
        if guardada > 0 { ultimaSincronizacao = Date(timeIntervalSinceReferenceDate: guardada) }
    }

    var descricao: EstadoDoICloud.Descricao {
        EstadoDoICloud.descrever(
            armazenamento: ContentorDeDados.armazenamento,
            conta: conta,
            ultimaSincronizacao: ultimaSincronizacao,
            ultimoErro: ultimoErro,
            agora: .now
        )
    }

    func comecar() {
        guard !aObservar else { return }
        aObservar = true
        Task { await atualizarConta() }
        Task {
            for await aviso in NotificationCenter.default.notifications(named: NSPersistentCloudKitContainer.eventChangedNotification) {
                guard let evento = aviso.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event,
                    let fim = evento.endDate,
                    evento.type != .setup
                else { continue }
                registar(fim: fim, sucesso: evento.succeeded)
            }
        }
        Task {
            for await _ in NotificationCenter.default.notifications(named: .CKAccountChanged) {
                await atualizarConta()
            }
        }
    }

    private func registar(fim: Date, sucesso: Bool) {
        ultimoErro = !sucesso
        guard sucesso else { return }
        ultimaSincronizacao = fim
        UserDefaults.standard.set(fim.timeIntervalSinceReferenceDate, forKey: Self.chave)
    }

    private func atualizarConta() async {
        guard ContentorDeDados.armazenamento == .iCloud else { return }
        let estado = try? await CKContainer(identifier: "iCloud.com.vitoriafonseca.lume").accountStatus()
        conta = switch estado {
        case .available: .disponivel
        case .noAccount: .semConta
        case .restricted, .temporarilyUnavailable: .indisponivel
        default: .aVerificar
        }
    }
}

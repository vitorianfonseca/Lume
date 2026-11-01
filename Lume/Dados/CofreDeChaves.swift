import Foundation
import Security

/// Segredos no Keychain do aparelho — a chave da API nunca passa
/// por UserDefaults nem aparece em cópias de segurança legíveis.
nonisolated enum CofreDeChaves {
    private static let servico = "com.aurea.lume"

    static let contaClaude = "chave-api-claude"
    /// O código de 4 dígitos do bloqueio da app — alternativa ou reserva ao Face ID.
    static let contaCodigoDeBloqueio = "codigo-bloqueio"
    /// O identificador da sessão com a Apple (`SessaoApple`).
    static let contaApple = "sessao-apple"

    /// Guardar texto vazio equivale a apagar.
    static func guardar(_ valor: String, para conta: String) {
        apagar(conta)
        guard !valor.isEmpty, let dados = valor.data(using: .utf8) else { return }
        let item: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servico,
            kSecAttrAccount as String: conta,
            kSecValueData as String: dados,
            // Só neste iPhone e com ele desbloqueado: não passa para outro
            // aparelho por uma cópia de segurança nem pelo Porta-chaves iCloud.
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        SecItemAdd(item as CFDictionary, nil)
    }

    static func ler(_ conta: String) -> String? {
        let consulta: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servico,
            kSecAttrAccount as String: conta,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var resultado: AnyObject?
        guard SecItemCopyMatching(consulta as CFDictionary, &resultado) == errSecSuccess,
              let dados = resultado as? Data else { return nil }
        return String(data: dados, encoding: .utf8)
    }

    /// Os segredos guardados antes de ficarem "só neste iPhone" passam a
    /// sê-lo: voltar a guardar aplica a nova proteção.
    static func protegerOsAntigos() {
        let feito = "segredosSoNesteIPhone"
        guard !UserDefaults.standard.bool(forKey: feito) else { return }
        defer { UserDefaults.standard.set(true, forKey: feito) }
        for conta in [contaClaude, contaCodigoDeBloqueio] {
            if let valor = ler(conta) { guardar(valor, para: conta) }
        }
    }

    static func apagar(_ conta: String) {
        let consulta: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servico,
            kSecAttrAccount as String: conta,
        ]
        SecItemDelete(consulta as CFDictionary)
    }
}

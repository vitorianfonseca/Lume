import AuthenticationServices
import Foundation
import Observation

/// "Iniciar sessão com a Apple", opcional. A Lume não tem servidor: a
/// sessão serve para ficar com o nome (e o email que a Apple der) sem os
/// escrever, e fica só neste iPhone — o identificador no Keychain, o
/// email nas preferências. Se a pessoa retirar a autorização nas
/// Definições do iPhone, a sessão termina sozinha no arranque seguinte.
@MainActor @Observable
final class SessaoApple {
    static let partilhada = SessaoApple()

    private static let chaveDoEmail = "emailDeConta"
    private static let chaveDoNome = "nomeDePerfil"

    private(set) var iniciada = CofreDeChaves.ler(CofreDeChaves.contaApple) != nil
    private(set) var email = UserDefaults.standard.string(forKey: chaveDoEmail).flatMap { $0.isEmpty ? nil : $0 }

    /// O resultado do botão da Apple. Devolve o nome próprio, quando a
    /// Apple o envia (só na primeira vez que a pessoa autoriza a Lume).
    @discardableResult
    func concluir(_ resultado: Result<ASAuthorization, Error>) -> String? {
        guard case .success(let autorizacao) = resultado,
              let credencial = autorizacao.credential as? ASAuthorizationAppleIDCredential
        else { return nil }

        CofreDeChaves.guardar(credencial.user, para: CofreDeChaves.contaApple)
        if let novo = credencial.email, !novo.isEmpty {
            email = novo
            UserDefaults.standard.set(novo, forKey: Self.chaveDoEmail)
        }
        iniciada = true

        let nome = Self.nomeParaPerfil(credencial.fullName)
        if let nome, Self.semNomeDePerfil {
            UserDefaults.standard.set(nome, forKey: Self.chaveDoNome)
        }
        return nome
    }

    /// No arranque: a autorização pode ter sido retirada fora da app.
    func verificar() async {
        guard let identificador = CofreDeChaves.ler(CofreDeChaves.contaApple) else { return }
        let estado = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: identificador)
        if estado == .revoked || estado == .notFound { terminar() }
    }

    /// Esquece a sessão. O nome e a foto do Perfil ficam: são da pessoa.
    func terminar() {
        CofreDeChaves.apagar(CofreDeChaves.contaApple)
        UserDefaults.standard.removeObject(forKey: Self.chaveDoEmail)
        email = nil
        iniciada = false
    }

    /// O nome próprio, ou o nome completo se a Apple só der esse.
    nonisolated static func nomeParaPerfil(_ componentes: PersonNameComponents?) -> String? {
        guard let componentes else { return nil }
        if let proprio = componentes.givenName?.trimmingCharacters(in: .whitespaces), !proprio.isEmpty {
            return proprio
        }
        let completo = PersonNameComponentsFormatter().string(from: componentes).trimmingCharacters(in: .whitespaces)
        return completo.isEmpty ? nil : completo
    }

    /// Ainda sem nome escolhido: vazio, ou o "O teu nome" das versões antigas.
    private static var semNomeDePerfil: Bool {
        let atual = UserDefaults.standard.string(forKey: chaveDoNome)?.trimmingCharacters(in: .whitespaces) ?? ""
        return atual.isEmpty || atual == DefinicoesView.nomePorOmissao
    }
}

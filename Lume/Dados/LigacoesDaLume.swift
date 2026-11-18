import Foundation

/// As páginas públicas da Lume (o site em `site/`, publicado no GitHub
/// Pages). A App Store pede a privacidade e os termos dentro da app, junto
/// à assinatura.
nonisolated enum LigacoesDaLume {
    static let site = URL(string: "https://vitorianfonseca.github.io/lume-site/")!
    static let privacidade = URL(string: "https://vitorianfonseca.github.io/lume-site/privacidade.html")!
    static let termos = URL(string: "https://vitorianfonseca.github.io/lume-site/termos.html")!
    static let suporte = URL(string: "https://vitorianfonseca.github.io/lume-site/suporte.html")!
    /// O servidor da Lumi (`servidor/lumi`): com o Lume Plus, o Claude funciona
    /// sem chave própria. Enquanto for `nil`, só funciona com chave da Anthropic.
    /// Trocar pelo endereço do `npm run deploy` (ver servidor/lumi/README.md).
    static let servidorDaLumi: URL? = nil

    /// Trocar pelo email de suporte antes de publicar (ver docs/LANCAMENTO.md).
    static let email = "EMAIL_DE_SUPORTE"

    static var escreverAoSuporte: URL? {
        URL(string: "mailto:\(email)?subject=Lume%20\(versao)")
    }

    /// "1.0 (1)" — a versão e o número da build.
    static var versao: String {
        let info = Bundle.main.infoDictionary
        let curta = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(curta) (\(build))"
    }
}

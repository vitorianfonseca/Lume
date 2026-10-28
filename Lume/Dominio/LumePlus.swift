import Foundation

/// O que é pago na Lume — tudo num sítio só, para mudar sem procurar.
/// O essencial (registar, orçamento, direitos, cópia de segurança, o tema
/// base) é sempre grátis; o Plus junta as ferramentas que vão mais longe.
nonisolated enum LumePlus {
    static let mensal = "com.vitoriafonseca.lume.plus.mensal"
    static let anual = "com.vitoriafonseca.lume.plus.anual"
    static let produtos = [anual, mensal]

    enum Funcionalidade: CaseIterable, Sendable {
        /// "Explica-me isto": cartas, faturas e contratos em simples.
        case explica
        /// A Lumi a fazer coisas: onde poupar, subscrições, repartir o dinheiro.
        case lumi
        /// Recibos verdes ou empresa, e a prestação da casa.
        case simuladores
        /// O plano para sair das dívidas.
        case planoDeDividas
        /// Todos os temas além dos dois base.
        case temasExtra

        var titulo: String {
            switch self {
            case .explica: String(localized: "Explica-me isto")
            case .lumi: String(localized: "A Lumi a trabalhar por ti")
            case .simuladores: String(localized: "Simuladores de trabalho e casa")
            case .planoDeDividas: String(localized: "Plano para sair das dívidas")
            case .temasExtra: String(localized: "Todos os temas")
            }
        }

        var descricao: String {
            switch self {
            case .explica: String(localized: "Fotografa uma carta ou fatura e percebe o que diz e o que tens de fazer.")
            case .lumi: String(localized: "Onde poupar, que subscrições cortar e como repartir o dinheiro que entra a meio do mês.")
            case .simuladores: String(localized: "Recibos verdes ou empresa, a prestação do crédito e o IMT Jovem.")
            case .planoDeDividas: String(localized: "A ordem certa para pagar, e quando ficas livre.")
            case .temasExtra: String(localized: "Vinte paletas, claras e escuras.")
            }
        }

        var simbolo: String {
            switch self {
            case .explica: "text.viewfinder"
            case .lumi: "bubble.left.and.text.bubble.right"
            case .simuladores: "slider.horizontal.3"
            case .planoDeDividas: "chart.line.downtrend.xyaxis"
            case .temasExtra: "paintpalette"
            }
        }
    }

    static func precisaDePlus(_ funcionalidade: Funcionalidade) -> Bool { true }

    /// Os temas grátis: o padrão e o original.
    static let temasGratis: Set<String> = ["ouro-branco", "marfim"]

    static func temaPrecisaDePlus(_ id: String) -> Bool { !temasGratis.contains(id) }

    static func temPlus(comprados: Set<String>) -> Bool {
        !comprados.isDisjoint(with: produtos)
    }

    /// As versões que a dona instala no próprio iPhone pelo Xcode têm Plus
    /// sem comprar. Distingue-as pelo perfil embutido: só os de programador
    /// têm `get-task-allow` a verdadeiro. As da App Store e do TestFlight
    /// não têm perfil ou têm-no a falso, e no simulador não há perfil —
    /// por isso ninguém mais recebe isto.
    static func versaoDeProgramador(perfil: String?) -> Bool {
        guard let perfil else { return false }
        let compacto = perfil.filter { !$0.isWhitespace }
        return compacto.contains("<key>get-task-allow</key><true/>")
    }

    /// O perfil embutido nesta instalação, se houver (lido uma vez).
    static let estaInstalacaoEDeProgramador: Bool = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let dados = try? Data(contentsOf: url) else { return false }
        // O perfil é um plist assinado (CMS); o XML vai lá dentro em claro.
        return versaoDeProgramador(perfil: String(decoding: dados, as: UTF8.self))
    }()

    /// Quanto se poupa, em %, no anual face a 12 meses do mensal.
    static func poupancaDoAnual(mensal: Decimal, anual: Decimal) -> Int? {
        let doze = mensal * 12
        guard doze > 0, anual < doze else { return nil }
        let fracao = (doze - anual) / doze * 100
        return Int((fracao as NSDecimalNumber).doubleValue.rounded(.down))
    }
}

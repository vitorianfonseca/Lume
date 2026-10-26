import Foundation

/// A moeda em que a pessoa vê os valores. Muda só a forma de escrever:
/// a Lume não converte nada. Sem escolha, segue a região do iPhone.
/// Fica no App Group para o widget escrever igual.
nonisolated enum Moeda {
    static let chave = "codigoDaMoeda"
    static let grupo = "group.com.vitoriafonseca.lume"

    /// As que aparecem primeiro na escolha; as outras ficam na pesquisa.
    static let comuns = ["EUR", "USD", "GBP", "BRL", "CHF", "CAD", "AUD", "JPY", "SEK", "NOK", "DKK", "PLN", "MXN", "AOA", "MZN", "CVE"]

    static var defaults: UserDefaults { UserDefaults(suiteName: grupo) ?? .standard }

    /// O código escolhido em Perfil → Moeda, ou nil para seguir a região.
    static var escolhido: String? {
        get { defaults.string(forKey: chave) }
        set { defaults.set(newValue, forKey: chave) }
    }

    static var atual: String { codigo(escolhido: escolhido, localidade: .current) }

    static func codigo(escolhido: String?, localidade: Locale) -> String {
        if let escolhido, !escolhido.isEmpty { return escolhido }
        return localidade.currency?.identifier ?? "EUR"
    }

    /// "Euro", "Dólar americano"… na língua da app.
    static func nome(_ codigo: String, localidade: Locale = .current) -> String {
        localidade.localizedString(forCurrencyCode: codigo)?.capitalizedPrimeiraLetra ?? codigo
    }

    /// "€", "$", "£"… como a região o escreve.
    static func simbolo(_ codigo: String, localidade: Locale = .current) -> String {
        let formatador = NumberFormatter()
        formatador.numberStyle = .currency
        formatador.locale = localidade
        formatador.currencyCode = codigo
        return formatador.currencySymbol ?? codigo
    }
}

nonisolated private extension String {
    var capitalizedPrimeiraLetra: String { prefix(1).uppercased() + dropFirst() }
}

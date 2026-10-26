import Foundation

nonisolated extension String {
    /// Este texto na língua da app, se estiver no catálogo; senão, igual.
    /// Para os componentes que recebem `String` (títulos, rótulos) — os
    /// literais em `Text("…")` já são traduzidos pelo SwiftUI.
    var traduzido: String {
        Bundle.main.localizedString(forKey: self, value: self, table: nil)
    }
}

/// A língua em que a app está a ser mostrada — para pedir aos modelos que
/// respondam nela (os pedidos continuam escritos em português).
nonisolated enum LinguaDaApp {
    static var codigo: String { Bundle.main.preferredLocalizations.first ?? "pt-PT" }

    static var ePortugues: Bool { codigo.hasPrefix("pt") }

    /// "português de Portugal", "inglês"…
    static var nomeNoPedido: String {
        guard !ePortugues else { return "português de Portugal" }
        return Locale(identifier: "pt_PT").localizedString(forLanguageCode: codigo) ?? "inglês"
    }
}

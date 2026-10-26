import Foundation

nonisolated extension String {
    /// Este texto na língua da app, se estiver no catálogo; senão, igual.
    /// Para os componentes que recebem `String` (títulos, rótulos) — os
    /// literais em `Text("…")` já são traduzidos pelo SwiftUI.
    var traduzido: String {
        Bundle.main.localizedString(forKey: self, value: self, table: nil)
    }
}

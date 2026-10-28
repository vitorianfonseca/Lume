import Foundation
import SwiftData
import Testing
@testable import Lume

@Suite("Esquema pronto para o iCloud")
struct EsquemaTests {
    /// O CloudKit recusa o contentor inteiro se uma relação não tiver inverso —
    /// e a app cai, sem aviso, para armazenamento só local.
    @Test("Todas as relações têm inverso")
    func relacoesComInverso() {
        let semInverso = ContentorDeDados.esquema.entities.flatMap { entidade in
            entidade.relationships.filter { $0.inverseKeyPath == nil && $0.inverseName == nil }.map { "\(entidade.name).\($0.name)" }
        }
        #expect(semInverso.isEmpty, "Sem inverso: \(semInverso)")
    }
}

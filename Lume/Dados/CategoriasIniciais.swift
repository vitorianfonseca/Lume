import Foundation
import SwiftData

/// As categorias com que uma instalação nova começa: as mesmas dos dados de
/// exemplo, sem limites, sem movimentos e sem contas. Também voltam depois
/// de "Repor a app", para a Lume nunca ficar sem onde arrumar um gasto.
@MainActor
enum CategoriasIniciais {
    static func criarSeVazio(em contexto: ModelContext) {
        let existentes = (try? contexto.fetchCount(FetchDescriptor<Categoria>())) ?? 0
        guard existentes == 0 else { return }
        let base: [(String, String, String)] = [
            ("Supermercado", "cart.fill", "7B8B6F"),
            ("Restauração", "fork.knife", "B0713C"),
            ("Transportes", "tram.fill", "5B7B94"),
            ("Casa", "house.fill", "8A8A85"),
            ("Subscrições", "play.rectangle.fill", "6E5B94"),
            ("Saúde", "cross.case.fill", "94525B"),
            ("Lazer", "ticket.fill", "C9A45A"),
            ("Roupa", "tshirt.fill", "9A7B94"),
        ]
        for (ordem, (nome, simbolo, cor)) in base.enumerated() {
            contexto.insert(Categoria(nome: nome, simbolo: simbolo, corHex: cor, ordem: ordem))
        }
        try? contexto.save()
    }
}

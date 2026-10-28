import Foundation
import SwiftData

/// Uma pasta no banco de documentos ("Casa", "Carro", "IRS 2026"…). Os
/// documentos apontam para ela pelo `id` (`Documento.pastaID`): sem
/// relação, apagar a pasta não apaga nada — os documentos ficam soltos.
@Model
final class PastaDeDocumentos {
    var id: UUID = UUID()
    var nome: String = ""
    var criadaEm: Date = Date.now

    init(nome: String) {
        self.id = UUID()
        self.nome = nome
        self.criadaEm = .now
    }
}

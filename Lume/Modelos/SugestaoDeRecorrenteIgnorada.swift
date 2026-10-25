import Foundation
import SwiftData

/// Guarda os nomes de comerciantes que a pessoa disse "não, obrigado" numa
/// sugestão de nova recorrente — para a Lume nunca voltar a insistir.
@Model
final class SugestaoDeRecorrenteIgnorada {
    /// Estável entre dispositivos — usado na cópia de segurança para ligar relações.
    var id: UUID = UUID()
    var nome: String = ""

    init(nome: String) {
        self.id = UUID()
        self.nome = nome
    }
}

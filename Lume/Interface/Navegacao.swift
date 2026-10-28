import SwiftUI

extension EnvironmentValues {
    /// Leva ao separador dos Documentos (com `digitalizar`, abre logo a
    /// câmara). Posto pela RaizView; fora dela (pré-visualizações, folhas
    /// soltas) é `nil` e quem o usa abre os documentos à sua maneira.
    @Entry var abrirDocumentos: ((_ digitalizar: Bool) -> Void)? = nil
}

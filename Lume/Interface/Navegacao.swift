import SwiftUI

extension EnvironmentValues {
    /// Leva ao separador dos Documentos (com `digitalizar`, abre logo a
    /// câmara). Posto pela RaizView; fora dela (pré-visualizações, folhas
    /// soltas) é `nil` e quem o usa abre os documentos à sua maneira.
    @Entry var abrirDocumentos: ((_ digitalizar: Bool) -> Void)? = nil
    /// O seletor Resumo | Registar do Início, posto pela RaizView; cada um
    /// dos dois ecrãs mostra-o por baixo do título. Fora do Início, nada.
    @Entry var seletorDoInicio: AnyView? = nil
}

/// Se a Lumi flutuante está recolhida (a deslizar para baixo numa lista).
@Observable
final class PresencaDaLumi {
    var recolhida = false
}

extension EnvironmentValues {
    @Entry var presencaDaLumi: PresencaDaLumi? = nil
}

/// Ao deslizar para baixo a Lumi encolhe-se para não tapar o que se lê;
/// ao subir, ou quando o scroll pára, volta. Aplica-se ao primeiro scroll
/// do ecrã.
private struct RecolheALumi: ViewModifier {
    @Environment(\.presencaDaLumi) private var presenca
    @State private var regresso: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { antes, agora in
                guard let presenca else { return }
                if agora > antes + 6, agora > 40, !presenca.recolhida {
                    presenca.recolhida = true
                } else if agora < antes - 6, presenca.recolhida {
                    presenca.recolhida = false
                }
            }
            .onScrollPhaseChange { _, fase in
                regresso?.cancel()
                guard fase == .idle else { return }
                regresso = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.9))
                    guard !Task.isCancelled else { return }
                    presenca?.recolhida = false
                }
            }
            .onDisappear { presenca?.recolhida = false }
    }
}

extension View {
    func recolheALumi() -> some View { modifier(RecolheALumi()) }
}

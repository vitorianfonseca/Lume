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

/// Como abrir a Lumi, posto pela RaizView. Não há botão: puxa-se o ecrã
/// para baixo, mais do que o normal (`puxarParaALumi`).
@Observable
final class PresencaDaLumi {
    var aoAbrir: () -> Void = {}
}

extension EnvironmentValues {
    @Entry var presencaDaLumi: PresencaDaLumi? = nil
}

/// Puxar para baixo no topo do ecrã, além do salto normal, abre a Lumi.
/// Ao começar a puxar há um toque leve e a Lumi espreita; passado o
/// limiar há um toque mais firme e largar abre a conversa. Aplica-se ao
/// primeiro scroll do ecrã.
private struct PuxarParaALumi: ViewModifier {
    static let limiar: CGFloat = 110

    @Environment(\.presencaDaLumi) private var presenca
    @State private var puxado: CGFloat = 0
    /// O dedo está no ecrã: o salto depois de um lançamento não conta.
    @State private var aPuxar = false

    private var comecou: Bool { aPuxar && puxado > 14 }
    private var pronto: Bool { aPuxar && puxado >= Self.limiar }

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: CGFloat.self) { -($0.contentOffset.y + $0.contentInsets.top) } action: { _, novo in
                puxado = max(0, novo)
            }
            .onScrollPhaseChange { antiga, nova in
                if nova == .interacting {
                    aPuxar = true
                } else if antiga == .interacting {
                    if puxado >= Self.limiar { presenca?.aoAbrir() }
                    aPuxar = false
                }
            }
            .overlay(alignment: .top) { indicador }
            .sensoryFeedback(.impact(weight: .light), trigger: comecou) { _, novo in novo }
            .sensoryFeedback(.impact(weight: .medium), trigger: pronto) { _, novo in novo }
            .accessibilityAction(named: Text("Falar com a Lumi")) { presenca?.aoAbrir() }
    }

    @ViewBuilder
    private var indicador: some View {
        if comecou {
            let fracao = min(puxado / Self.limiar, 1)
            VStack(spacing: 6) {
                PersonagemDaLumi(lado: 34, estado: pronto ? .contente : .atento, comSombra: false)
                Text(pronto ? String(localized: "Larga para falar com a Lumi") : String(localized: "Puxa para falar com a Lumi"))
                    .font(Tema.fonte(12, .medium))
                    .foregroundStyle(pronto ? Tema.castanho : Tema.tintaSuave)
                    .contentTransition(.opacity)
            }
            .scaleEffect(0.7 + 0.3 * fracao)
            .opacity(fracao)
            .padding(.top, min(puxado, Self.limiar) * 0.15)
            .animation(.snappy(duration: 0.2), value: pronto)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

extension View {
    func puxarParaALumi() -> some View { modifier(PuxarParaALumi()) }
}

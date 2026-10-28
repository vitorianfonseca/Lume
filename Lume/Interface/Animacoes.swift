import SwiftUI

/// O movimento da Lume: poucas curvas, sempre as mesmas, para a app inteira
/// mexer da mesma maneira. Curtas de propósito — confirmam o que mudou sem
/// fazer esperar. Com "Reduzir movimento" ligado, tudo passa a cortes secos
/// ou a desvanecer.
extension Tema {
    enum Movimento {
        /// Mudanças pequenas: um chip, um filtro, um interruptor.
        static let rapido = Animation.snappy(duration: 0.25)
        /// Coisas que entram, saem ou mudam de tamanho: cartões, secções.
        static let mola = Animation.spring(duration: 0.4, bounce: 0.15)
        /// Valores e cores a mudar no sítio.
        static let suave = Animation.smooth(duration: 0.3)
        /// Atraso entre elementos que entram em cascata.
        static let cascata = 0.04

        /// A curva certa, ou nenhuma quando o sistema pede menos movimento.
        static func ou(_ animacao: Animation, reduzir: Bool) -> Animation? {
            reduzir ? nil : animacao
        }
    }
}

extension AnyTransition {
    /// Um cartão que aparece ou desaparece: desvanece e assenta.
    static var cartao: AnyTransition {
        .opacity.combined(with: .scale(scale: 0.96, anchor: .top))
    }

    /// Um aviso ou linha que surge por cima do que já lá estava.
    static var deslizarDeCima: AnyTransition {
        .opacity.combined(with: .move(edge: .top))
    }
}

/// A primeira vez que um ecrã aparece, o conteúdo entra em cascata:
/// cada bloco desvanece e sobe 10 pt, um pouco depois do anterior.
/// Só na primeira vez — ao voltar ao separador, já lá está.
private struct Entrada: ViewModifier {
    let ordem: Int
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var visivel = false

    func body(content: Content) -> some View {
        content
            .opacity(visivel || reduzirMovimento ? 1 : 0)
            .offset(y: visivel || reduzirMovimento ? 0 : 10)
            .onAppear {
                guard !visivel else { return }
                // A cascata nunca passa de ~0,3 s, mesmo com muitos blocos.
                let atraso = Double(min(ordem, 8)) * Tema.Movimento.cascata
                withAnimation(.smooth(duration: 0.45).delay(atraso)) { visivel = true }
            }
    }
}

extension View {
    /// Entrada em cascata ao aparecer pela primeira vez (`ordem` 0, 1, 2…).
    func entrada(_ ordem: Int = 0) -> some View {
        modifier(Entrada(ordem: ordem))
    }

    /// Um número que muda roda os algarismos em vez de saltar.
    func numeroAnimado(_ valor: Double) -> some View {
        contentTransition(.numericText(value: valor))
            .animation(Tema.Movimento.suave, value: valor)
    }

    func numeroAnimado(_ valor: Decimal) -> some View {
        numeroAnimado(NSDecimalNumber(decimal: valor).doubleValue)
    }
}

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

/// Os ecrãs aparecem já no sítio, sem cascata: ela não gostou de ver o
/// conteúdo a entrar aos bocados ao abrir uma página pela primeira vez.
/// Ao rolar, o bloco que desce para trás da barra de vidro afasta-se um
/// pouco (encolhe e desvanece), para dar profundidade.
private struct Entrada: ViewModifier {
    let ordem: Int
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    func body(content: Content) -> some View {
        let reduzir = reduzirMovimento
        // Só nos últimos 160 pt do ecrã: um cartão alto que ainda está quase
        // todo à vista não desbota.
        return content.visualEffect { vista, geometria in
            let quadro = geometria.frame(in: .scrollView(axis: .vertical))
            let altura = geometria.bounds(of: .scrollView(axis: .vertical))?.height ?? .infinity
            let t = reduzir ? 0 : min(max((quadro.minY - (altura - 160)) / 160, 0), 1)
            return vista
                .scaleEffect(1 - 0.05 * t, anchor: .top)
                .opacity(1 - 0.4 * t)
        }
    }
}

extension View {
    /// A ordem do bloco no ecrã (`ordem` 0, 1, 2…). Já não anima.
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

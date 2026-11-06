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
    /// A origem de um zoom: a folha aberta com `zoom(de:em:)` nasce daqui e
    /// volta para aqui ao fechar (a transição de zoom do sistema, como nas
    /// Fotos — com "Reduzir movimento" o sistema troca-a por um esbatido).
    func origemDoZoom(_ id: some Hashable, em espaco: Namespace.ID) -> some View {
        matchedTransitionSource(id: id, in: espaco) { origem in
            origem
                .background(Tema.superficie)
                .clipShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao, style: .continuous))
        }
    }

    /// Uma folha ou ecrã que cresce a partir da sua `origemDoZoom`.
    func zoom(de id: some Hashable, em espaco: Namespace.ID) -> some View {
        navigationTransition(.zoom(sourceID: id, in: espaco))
    }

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

// MARK: - Revelações (boas-vindas e momentos de marca)

/// Uma página que chega de dentro do desfoque: aparece, foca e assenta
/// alguns pontos ao lado. É a `blurReplace` do sistema com o deslize que
/// diz para que lado se andou.
struct Revelacao: Transition {
    /// Para onde está a página quando ainda não chegou (ou já saiu).
    var deslocamento: CGFloat = 0
    var desfoque: CGFloat = 10
    /// Abaixo de 1 vem de trás; acima de 1 dissolve-se na direção de quem vê.
    var escala: CGFloat = 0.985

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : desfoque)
            .scaleEffect(phase.isIdentity ? 1 : escala)
            .offset(x: phase.isIdentity ? 0 : deslocamento)
    }
}

/// Desenha um texto letra a letra a sair do desfoque, numa onda curta da
/// esquerda para a direita (o `TextRenderer` da WWDC24). Com `progresso` 1
/// é texto normal; a 0 está invisível.
struct RevelacaoDeTexto: TextRenderer, Animatable {
    var progresso: Double
    /// Quanto da animação é atraso entre a primeira e a última letra.
    var onda: Double = 0.55

    var animatableData: Double {
        get { progresso }
        set { progresso = newValue }
    }

    func draw(layout: Text.Layout, in contexto: inout GraphicsContext) {
        let fatias = layout.flatMap { linha in linha.flatMap { $0 } }
        let total = Double(max(fatias.count - 1, 1))
        for (indice, fatia) in fatias.enumerated() {
            let inicio = onda * Double(indice) / total
            let local = min(max((progresso - inicio) / (1 - onda), 0), 1)
            // Uma curva que abranda no fim: as letras assentam, não param.
            let t = 1 - pow(1 - local, 3)
            var copia = contexto
            copia.opacity = t
            if t < 1 { copia.addFilter(.blur(radius: (1 - t) * 6)) }
            copia.translateBy(x: 0, y: (1 - t) * 10)
            copia.draw(fatia)
        }
    }
}

/// A transição de um título que entra com a `RevelacaoDeTexto`.
struct TextoQueSurge: Transition {
    static var properties: TransitionProperties { TransitionProperties(hasMotion: true) }

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.textRenderer(RevelacaoDeTexto(progresso: phase.isIdentity ? 1 : 0))
    }
}

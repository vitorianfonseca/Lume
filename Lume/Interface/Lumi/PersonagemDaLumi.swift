import SwiftUI

/// A Lumi da conversa, com cara: uma gotinha de luz macia, creme em cima e
/// âmbar em baixo, de olhos grandes e bochechas coradas, com uma antena
/// que acaba na estrela dourada da Lume. Desenhada à mão num `Canvas`
/// (sem ficheiros de animação), com volume — luz por cima, sombra por
/// dentro do contorno, reflexo no rebordo — para ficar nítida dos 30 aos
/// 160 pt.
///
/// - repouso: respira, balança, pestaneja e olha à volta;
/// - atento: olhos maiores, a olhar para ti;
/// - aPensar: inclina a cabeça, olha para cima e a estrela pulsa;
/// - contente: olhos em arco, sorriso aberto, saltinhos e um aceno.
struct PersonagemDaLumi: View {
    var lado: CGFloat = 48
    var estado: SeloDaLumi.Estado = .repouso
    /// Muda de fora para um pulo.
    var celebrar = 0
    /// Nas falas antigas da conversa fica quieta.
    var animado = true
    /// Um instante fixo, para pré-visualizações e capturas.
    var tempo: Double?

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private var parado: Bool { reduzirMovimento || !animado || tempo != nil }

    var body: some View {
        TimelineView(.animation(paused: parado)) { contexto in
            let t = tempo ?? (parado ? 0.6 : contexto.date.timeIntervalSinceReferenceDate)
            Canvas { ctx, tamanho in
                Desenho(t: t, estado: estado, parado: parado && tempo == nil, lado: tamanho.width)
                    .desenhar(em: ctx)
            }
        }
        .frame(width: lado, height: lado)
        .phaseAnimator([0.0, -0.18, 0.0], trigger: celebrar) { vista, salto in
            vista.offset(y: salto * lado)
        } animation: { _ in .spring(duration: 0.26, bounce: 0.4) }
        .accessibilityHidden(true)
    }
}

// MARK: - Desenho

/// Tudo em unidades de 0 a 1 (multiplicadas pelo lado), com o chão em 0,95.
private struct Desenho {
    let t: Double
    let estado: SeloDaLumi.Estado
    /// Sem movimento: pose neutra, olhos abertos.
    let parado: Bool
    let lado: CGFloat

    private var pequena: Bool { lado < 56 }

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * lado, y: y * lado) }
    private func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: (x - w / 2) * lado, y: (y - h / 2) * lado, width: w * lado, height: h * lado)
    }

    // MARK: Movimento

    /// Respiração: encher o peito (mais alta, mais estreita) e soltar.
    private var respira: CGFloat { parado ? 0 : CGFloat(sin(t * 2.0)) * 0.022 }

    /// Saltinhos quando está contente: sobe, cai, encolhe ao aterrar, pausa.
    private var salto: (altura: CGFloat, esmaga: CGFloat) {
        guard estado == .contente, !parado else { return (0, 0) }
        let fase = (t * 0.9).truncatingRemainder(dividingBy: 1)
        if fase < 0.32 { return (CGFloat(sin(fase / 0.32 * .pi)) * 0.075, 0) }
        if fase < 0.46 { return (0, CGFloat(sin((fase - 0.32) / 0.14 * .pi)) * 0.07) }
        return (0, 0)
    }

    /// Inclinação do corpo (radianos), à volta dos pés.
    private var inclinacao: CGFloat {
        if parado { return estado == .aPensar ? -0.08 : 0 }
        let balanco = CGFloat(sin(t * 0.9)) * 0.035
        return estado == .aPensar ? -0.09 + balanco * 0.3 : balanco
    }

    /// Para onde olha: a pensar, para cima; atenta, para ti; senão vagueia
    /// e muda de sítio a cada ~3 s, com um salto rápido de olhos.
    private var olhar: CGPoint {
        switch estado {
        case .aPensar: return CGPoint(x: 0.022, y: -0.03)
        case .atento: return CGPoint(x: 0, y: 0.006)
        default:
            guard !parado else { return .zero }
            let periodo = 3.2
            let k = floor(t / periodo)
            let w = min(1, (t - k * periodo) / 0.18)
            let suave = w * w * (3 - 2 * w)
            let a = alvo(k - 1), b = alvo(k)
            return CGPoint(x: a.x + (b.x - a.x) * suave, y: a.y + (b.y - a.y) * suave)
        }
    }

    private func alvo(_ k: Double) -> CGPoint {
        func ruido(_ s: Double) -> Double {
            let v = sin(s * 12.9898 + 78.233) * 43758.5453
            return v - floor(v)
        }
        // Uma em cada três vezes olha em frente.
        if Int(k) % 3 == 0 { return .zero }
        return CGPoint(x: (ruido(k) - 0.5) * 0.04, y: (ruido(k + 0.5) - 0.5) * 0.022)
    }

    /// Pestaneja a cada ~4 s, e às vezes duas vezes seguidas.
    private var abertura: CGFloat {
        guard !parado else { return 1 }
        let ciclo = t.truncatingRemainder(dividingBy: 4.1)
        func fecho(_ inicio: Double) -> CGFloat {
            let x = (ciclo - inicio) / 0.13
            guard (0...1).contains(x) else { return 1 }
            return CGFloat(1 - sin(x * .pi) * 0.92)
        }
        return min(fecho(0), Int(t / 4.1) % 3 == 0 ? fecho(0.2) : 1)
    }

    // MARK: Cena

    func desenhar(em contexto: GraphicsContext) {
        let (altura, esmaga) = salto

        // A sombra no chão encolhe quando ela sobe.
        var chao = contexto
        chao.addFilter(.blur(radius: lado * 0.02))
        chao.fill(Path(ellipseIn: r(0.5, 0.95, 0.62 - altura * 2.2, 0.06)),
                  with: .color(Cor.sombra.opacity(Double(0.24 - altura * 1.4))))

        var ctx = contexto
        // Presa aos pés: respira, esmaga ao aterrar, inclina e salta.
        let pe = p(0.5, 0.95)
        ctx.translateBy(x: pe.x, y: pe.y - altura * lado)
        ctx.rotate(by: .radians(Double(inclinacao)))
        ctx.scaleBy(x: 1 - respira * 0.6 + esmaga * 0.8, y: 1 + respira - esmaga)
        ctx.translateBy(x: -pe.x, y: -pe.y)

        bracos(ctx)
        pes(ctx)
        antena(ctx)
        corpo(ctx)
        cara(ctx)
        if !pequena { faiscas(ctx) }
    }

    // MARK: Corpo

    /// Estreito e redondo em cima, largo e assente em baixo.
    private var formaDoCorpo: Path {
        let x0: CGFloat = 0.15, y0: CGFloat = 0.27, w: CGFloat = 0.70, h: CGFloat = 0.64
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { p(x0 + x * w, y0 + y * h) }
        var forma = Path()
        forma.move(to: q(0.5, 0))
        forma.addCurve(to: q(1, 0.64), control1: q(0.82, 0), control2: q(1, 0.30))
        forma.addCurve(to: q(0.5, 1), control1: q(1, 0.93), control2: q(0.78, 1))
        forma.addCurve(to: q(0, 0.64), control1: q(0.22, 1), control2: q(0, 0.93))
        forma.addCurve(to: q(0.5, 0), control1: q(0, 0.30), control2: q(0.18, 0))
        forma.closeSubpath()
        return forma
    }

    private func corpo(_ ctx: GraphicsContext) {
        let forma = formaDoCorpo
        // Volume: a luz vem de cima, à esquerda.
        ctx.fill(forma, with: .radialGradient(
            Gradient(stops: [
                .init(color: Cor.luz, location: 0),
                .init(color: Cor.creme, location: 0.38),
                .init(color: Cor.mel, location: 0.74),
                .init(color: Cor.ambar, location: 1),
            ]),
            center: p(0.40, 0.42), startRadius: 0, endRadius: lado * 0.55
        ))

        var dentro = ctx
        dentro.clip(to: forma)
        // Um rubor quente na barriga, como o Sol a pôr-se.
        var rubor = dentro
        rubor.addFilter(.blur(radius: lado * 0.07))
        rubor.fill(Path(ellipseIn: r(0.5, 0.93, 0.8, 0.34)), with: .color(Cor.rubor.opacity(0.5)))
        // Sombra por dentro do contorno: o corpo deixa de parecer chapado.
        var orla = dentro
        orla.addFilter(.blur(radius: lado * 0.025))
        orla.stroke(forma, with: .color(Cor.orla.opacity(0.55)), lineWidth: lado * 0.07)
        // Reflexo no rebordo direito, a luz que dá a volta.
        var rebordo = dentro
        rebordo.addFilter(.blur(radius: lado * 0.022))
        rebordo.fill(Path(ellipseIn: r(0.83, 0.63, 0.07, 0.30)), with: .color(.white.opacity(0.4)))
        // Brilho macio e o ponto de luz.
        var brilho = dentro
        brilho.addFilter(.blur(radius: lado * 0.035))
        brilho.fill(Path(ellipseIn: r(0.37, 0.41, 0.24, 0.14)), with: .color(.white.opacity(0.75)))
        var ponto = dentro
        ponto.addFilter(.blur(radius: lado * 0.006))
        ponto.fill(Path(ellipseIn: r(0.33, 0.385, 0.07, 0.035)), with: .color(.white.opacity(0.95)))

        ctx.stroke(forma, with: .color(Cor.contorno.opacity(0.35)), lineWidth: max(0.5, lado * 0.006))
    }

    private func pes(_ ctx: GraphicsContext) {
        for x in [0.38, 0.62] as [CGFloat] {
            ctx.fill(Path(ellipseIn: r(x, 0.915, 0.17, 0.085)), with: .linearGradient(
                Gradient(colors: [Cor.mel, Cor.ambar, Cor.orla]),
                startPoint: p(x, 0.88), endPoint: p(x, 0.96)
            ))
        }
    }

    /// Dois braços curtos a espreitar dos lados. Contente, o direito acena.
    private func bracos(_ ctx: GraphicsContext) {
        let aceno: Double = estado == .contente && !parado ? sin(t * 9) * 0.35 - 1.9 : 0
        let respiraBraco: Double = parado ? 0 : sin(t * 2.0 + 0.6) * 0.06
        for (sentido, angulo) in [(-1.0, 0.45 + respiraBraco), (1.0, -0.45 - respiraBraco + aceno)] {
            var braco = ctx
            let ombro = p(0.5 + CGFloat(sentido) * 0.30, 0.66)
            braco.translateBy(x: ombro.x, y: ombro.y)
            braco.rotate(by: .radians(angulo))
            let forma = Path(ellipseIn: CGRect(x: -lado * 0.055, y: -lado * 0.02, width: lado * 0.11, height: lado * 0.16))
            braco.fill(forma, with: .linearGradient(
                Gradient(colors: [Cor.creme, Cor.mel, Cor.ambar]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: lado * 0.15)
            ))
        }
    }

    // MARK: Cara

    private func cara(_ ctx: GraphicsContext) {
        let atento = estado == .atento
        let olho = CGSize(width: atento ? 0.125 : 0.115, height: atento ? 0.165 : 0.15)
        let alvo = olhar

        // Bochechas, com um pontinho de luz.
        for x in [0.30, 0.70] as [CGFloat] {
            var bochecha = ctx
            bochecha.addFilter(.blur(radius: lado * 0.022))
            bochecha.fill(Path(ellipseIn: r(x, 0.70, 0.12, 0.065)),
                          with: .color(Cor.bochecha.opacity(estado == .contente ? 0.7 : 0.5)))
            if !pequena {
                ctx.fill(Path(ellipseIn: r(x + 0.02, 0.69, 0.014, 0.014)), with: .color(.white.opacity(0.7)))
            }
        }

        for x in [0.395, 0.605] as [CGFloat] {
            let c = CGPoint(x: x + alvo.x * 0.4, y: 0.585 + alvo.y * 0.4)
            if estado == .contente {
                var arco = Path()
                arco.move(to: p(c.x - olho.width * 0.5, c.y + 0.015))
                arco.addQuadCurve(to: p(c.x + olho.width * 0.5, c.y + 0.015), control: p(c.x, c.y - 0.075))
                ctx.stroke(arco, with: .color(Cor.olho), style: StrokeStyle(lineWidth: lado * 0.03, lineCap: .round))
            } else {
                olhoAberto(ctx, centro: c, tamanho: olho, olhar: alvo)
            }
        }

        boca(ctx)
    }

    private func olhoAberto(_ ctx: GraphicsContext, centro: CGPoint, tamanho: CGSize, olhar: CGPoint) {
        var olho = ctx
        // Pestanejar: o olho achata-se à volta do centro.
        let c = p(centro.x, centro.y)
        olho.translateBy(x: c.x, y: c.y)
        olho.scaleBy(x: 1, y: abertura)
        olho.translateBy(x: -c.x, y: -c.y)

        let forma = Path(ellipseIn: r(centro.x, centro.y, tamanho.width, tamanho.height))
        // Escuro em cima, âmbar quente em baixo: o olhar com fundo.
        olho.fill(forma, with: .radialGradient(
            Gradient(stops: [
                .init(color: Cor.iris, location: 0),
                .init(color: Cor.irisFundo, location: 0.45),
                .init(color: Cor.olho, location: 1),
            ]),
            center: p(centro.x + olhar.x * 0.5, centro.y + tamanho.height * 0.28),
            startRadius: 0, endRadius: lado * tamanho.height * 0.62
        ))
        guard abertura > 0.4 else { return }
        // Os brilhos seguem o olhar só um pouco: parecem molhados.
        let bx = centro.x + olhar.x * 0.3, by = centro.y + olhar.y * 0.3
        olho.fill(Path(ellipseIn: r(bx + tamanho.width * 0.2, by - tamanho.height * 0.22, tamanho.width * 0.44, tamanho.width * 0.44)),
                  with: .color(.white))
        olho.fill(Path(ellipseIn: r(bx - tamanho.width * 0.22, by + tamanho.height * 0.24, tamanho.width * 0.18, tamanho.width * 0.18)),
                  with: .color(.white.opacity(0.85)))
        if !pequena {
            var reflexo = olho
            reflexo.clip(to: forma)
            reflexo.addFilter(.blur(radius: lado * 0.006))
            reflexo.stroke(Path(ellipseIn: r(centro.x, centro.y + tamanho.height * 0.06, tamanho.width * 0.82, tamanho.height * 0.82)),
                           with: .color(Cor.iris.opacity(0.35)), lineWidth: lado * 0.006)
        }
    }

    private func boca(_ ctx: GraphicsContext) {
        let y: CGFloat = 0.685
        switch estado {
        case .aPensar:
            ctx.fill(Path(ellipseIn: r(0.53, y + 0.005, 0.035, 0.04)), with: .color(Cor.olho))
        case .contente:
            var boca = Path()
            boca.move(to: p(0.44, y - 0.01))
            boca.addQuadCurve(to: p(0.56, y - 0.01), control: p(0.5, y))
            boca.addQuadCurve(to: p(0.44, y - 0.01), control: p(0.5, y + 0.11))
            boca.closeSubpath()
            ctx.fill(boca, with: .color(Cor.olho))
            var lingua = ctx
            lingua.clip(to: boca)
            lingua.fill(Path(ellipseIn: r(0.5, y + 0.05, 0.08, 0.05)), with: .color(Cor.lingua))
        default:
            var sorriso = Path()
            sorriso.move(to: p(0.465, y))
            sorriso.addQuadCurve(to: p(0.535, y), control: p(0.5, y + (estado == .atento ? 0.045 : 0.035)))
            ctx.stroke(sorriso, with: .color(Cor.olho), style: StrokeStyle(lineWidth: max(1, lado * 0.017), lineCap: .round))
        }
    }

    // MARK: Antena e estrela

    /// Onde fica a estrela: a antena atrasa-se ao balanço, como uma mola.
    private var ponta: CGPoint {
        guard !parado else { return CGPoint(x: 0.5, y: 0.12) }
        let atraso = CGFloat(sin(t * 0.9 - 0.7)) * 0.03 + (estado == .contente ? CGFloat(sin(t * 5.6)) * 0.015 : 0)
        return CGPoint(x: 0.5 - atraso, y: 0.12 - CGFloat(sin(t * 2.0)) * 0.006)
    }

    private func antena(_ ctx: GraphicsContext) {
        let topo = ponta
        var haste = Path()
        haste.move(to: p(0.5, 0.29))
        haste.addQuadCurve(to: p(topo.x, topo.y + 0.03), control: p(0.5 + (0.5 - topo.x) * 0.6, 0.21))
        ctx.stroke(haste, with: .linearGradient(
            Gradient(colors: [Cor.mel, Cor.ouro]),
            startPoint: p(0.5, 0.29), endPoint: p(topo.x, topo.y)
        ), style: StrokeStyle(lineWidth: lado * 0.022, lineCap: .round))

        let pensa = estado == .aPensar
        let pulso: CGFloat = parado ? 1 : 1 + CGFloat(sin(t * (pensa ? 6 : 1.7))) * (pensa ? 0.16 : 0.06)
        let raio = 0.085 * pulso
        // Halo: a estrela é luz, não um autocolante.
        var halo = ctx
        halo.addFilter(.blur(radius: lado * (pensa ? 0.07 : 0.05)))
        halo.fill(Path(ellipseIn: r(topo.x, topo.y, raio * 2.2, raio * 2.2)), with: .color(Cor.halo.opacity(pensa ? 0.75 : 0.5)))

        var estrela = ctx
        let c = p(topo.x, topo.y)
        estrela.translateBy(x: c.x, y: c.y)
        estrela.rotate(by: .radians(parado ? 0 : sin(t * 1.1) * 0.12))
        let medida = raio * lado
        estrela.fill(Self.estrela(raio: medida), with: .linearGradient(
            Gradient(stops: [
                .init(color: Cor.ouroClaro, location: 0),
                .init(color: Cor.ouro, location: 0.5),
                .init(color: Cor.ouroEscuro, location: 1),
            ]),
            startPoint: CGPoint(x: -medida, y: -medida),
            endPoint: CGPoint(x: medida, y: medida)
        ))
        estrela.fill(Path(ellipseIn: CGRect(x: -medida * 0.32, y: -medida * 0.42, width: medida * 0.3, height: medida * 0.3)),
                     with: .color(.white.opacity(0.85)))
    }

    /// A estrela de quatro pontas, de lados côncavos.
    private static func estrela(raio: CGFloat) -> Path {
        var forma = Path()
        let dentro = raio * 0.2
        forma.move(to: CGPoint(x: 0, y: -raio))
        forma.addQuadCurve(to: CGPoint(x: raio, y: 0), control: CGPoint(x: dentro, y: -dentro))
        forma.addQuadCurve(to: CGPoint(x: 0, y: raio), control: CGPoint(x: dentro, y: dentro))
        forma.addQuadCurve(to: CGPoint(x: -raio, y: 0), control: CGPoint(x: -dentro, y: dentro))
        forma.addQuadCurve(to: CGPoint(x: 0, y: -raio), control: CGPoint(x: -dentro, y: -dentro))
        forma.closeSubpath()
        return forma
    }

    /// Faíscas de luz que sobem da estrela e se apagam.
    private func faiscas(_ ctx: GraphicsContext) {
        guard !parado else { return }
        let topo = ponta
        let quantas = estado == .aPensar ? 4 : 3
        let velocidade = estado == .aPensar ? 0.7 : 0.35
        for i in 0..<quantas {
            let fase = (t * velocidade + Double(i) / Double(quantas)).truncatingRemainder(dividingBy: 1)
            let sentido = i.isMultiple(of: 2) ? 1.0 : -1.0
            let x = topo.x + CGFloat(sentido * (0.06 + fase * 0.07) + sin(fase * 6 + Double(i)) * 0.012)
            let y = topo.y + 0.03 - CGFloat(fase) * 0.13
            let medida = CGFloat(0.02 + sin(fase * .pi) * 0.012) * lado
            var faisca = ctx
            faisca.opacity = sin(fase * .pi)
            let c = p(x, y)
            faisca.translateBy(x: c.x, y: c.y)
            var halo = faisca
            halo.addFilter(.blur(radius: lado * 0.012))
            halo.fill(Path(ellipseIn: CGRect(x: -medida, y: -medida, width: medida * 2, height: medida * 2)),
                      with: .color(Cor.halo.opacity(0.6)))
            faisca.fill(Self.estrela(raio: medida), with: .color(Cor.ouroClaro))
        }
    }
}

// MARK: - Cores

/// A Lumi é luz: as mesmas cores no claro e no escuro.
private enum Cor {
    static let luz = Color(red: 1.00, green: 0.99, blue: 0.95)
    static let creme = Color(red: 1.00, green: 0.93, blue: 0.78)
    static let mel = Color(red: 0.98, green: 0.82, blue: 0.55)
    static let ambar = Color(red: 0.93, green: 0.66, blue: 0.38)
    static let orla = Color(red: 0.85, green: 0.52, blue: 0.27)
    static let rubor = Color(red: 0.97, green: 0.60, blue: 0.48)
    static let contorno = Color(red: 0.70, green: 0.42, blue: 0.18)
    static let olho = Color(red: 0.20, green: 0.10, blue: 0.04)
    static let irisFundo = Color(red: 0.42, green: 0.20, blue: 0.06)
    static let iris = Color(red: 0.86, green: 0.50, blue: 0.16)
    static let bochecha = Color(red: 1.00, green: 0.50, blue: 0.45)
    static let lingua = Color(red: 0.95, green: 0.45, blue: 0.42)
    static let ouroClaro = Color(red: 1.00, green: 0.95, blue: 0.76)
    static let ouro = Color(red: 0.93, green: 0.70, blue: 0.33)
    static let ouroEscuro = Color(red: 0.66, green: 0.38, blue: 0.10)
    static let halo = Color(red: 1.00, green: 0.82, blue: 0.45)
    static let sombra = Color(red: 0.35, green: 0.22, blue: 0.10)
}

#Preview("Personagem da Lumi") {
    VStack(spacing: 32) {
        HStack(spacing: 24) {
            PersonagemDaLumi(lado: 34)
            PersonagemDaLumi(lado: 44, estado: .aPensar)
            PersonagemDaLumi(lado: 56, estado: .contente)
        }
        HStack(spacing: 24) {
            PersonagemDaLumi(lado: 140)
            PersonagemDaLumi(lado: 140, estado: .aPensar)
        }
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Tema.fundo)
}

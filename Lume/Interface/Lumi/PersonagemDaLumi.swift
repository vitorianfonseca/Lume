import SwiftUI

/// A Lumi da conversa, com cara: uma gotinha de luz macia, creme em cima e
/// dourada em baixo, de olhos grandes e bochechas coradas, com uma estrela
/// a cintilar no topo da cabeça. Desenhada à mão em SwiftUI (sem ficheiros
/// de animação), para ficar nítida dos 30 aos 120 pt.
///
/// - repouso: respira devagar e pestaneja de vez em quando;
/// - atento: olhos maiores;
/// - aPensar: olha para cima e a estrela pulsa;
/// - contente: olhos em arco, sorriso aberto e saltinhos.
struct PersonagemDaLumi: View {
    var lado: CGFloat = 48
    var estado: SeloDaLumi.Estado = .repouso
    /// Muda de fora para um pulo.
    var celebrar = 0
    /// Nas falas antigas da conversa fica quieta.
    var animado = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private var parado: Bool { reduzirMovimento || !animado }

    var body: some View {
        TimelineView(.animation(paused: parado)) { contexto in
            let t = parado ? 0 : contexto.date.timeIntervalSinceReferenceDate
            figura(t)
        }
        .frame(width: lado, height: lado)
        .phaseAnimator([0.0, -0.16, 0.0], trigger: celebrar) { vista, salto in
            vista.offset(y: salto * lado)
        } animation: { _ in .spring(duration: 0.26, bounce: 0.4) }
        .accessibilityHidden(true)
    }

    // MARK: - Figura

    private func figura(_ t: Double) -> some View {
        let l = lado
        let respira = sin(t * 2.1) * 0.025
        let salto = estado == .contente ? max(0, sin(t * 7)) * 0.06 : 0
        let largura = l * 0.80, altura = l * 0.74

        return ZStack(alignment: .bottom) {
            // A sombra no chão encolhe quando ela salta.
            Ellipse()
                .fill(Cor.sombra.opacity(0.22 - salto))
                .frame(width: largura * (0.72 - salto), height: l * 0.07)
                .blur(radius: l * 0.02)

            ZStack(alignment: .top) {
                pes(largura: largura)
                    .frame(height: altura + l * 0.16 + l * 0.035, alignment: .bottom)
                corpo(largura: largura, altura: altura, t: t)
                    .padding(.top, l * 0.16)
                estrela(t)
                    .offset(y: -l * 0.01)
            }
            .frame(width: largura, height: altura + l * 0.16 + l * 0.035, alignment: .top)
            // Respira só na altura, presa ao chão, como quem enche o peito.
            .scaleEffect(x: 1 - respira * 0.5, y: 1 + respira, anchor: .bottom)
            .offset(y: -l * 0.03 - salto * l)
        }
        .frame(width: l, height: l, alignment: .bottom)
    }

    private func corpo(largura: CGFloat, altura: CGFloat, t: Double) -> some View {
        FormaDaLumi()
            .fill(
                LinearGradient(
                    colors: [Cor.topo, Cor.meio, Cor.base],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay {
                // Luz macia por cima, à esquerda, como no vidro fosco.
                Ellipse()
                    .fill(.white.opacity(0.85))
                    .frame(width: largura * 0.26, height: altura * 0.16)
                    .blur(radius: largura * 0.04)
                    .offset(x: -largura * 0.18, y: -altura * 0.24)
            }
            .mask(FormaDaLumi())
            .overlay { FormaDaLumi().stroke(Cor.contorno.opacity(0.55), lineWidth: max(0.5, largura * 0.012)) }
            .overlay { cara(largura: largura, altura: altura, t: t) }
            .frame(width: largura, height: altura)
    }

    /// Dois pezinhos redondos a espreitar por baixo.
    private func pes(largura: CGFloat) -> some View {
        HStack(spacing: largura * 0.16) {
            ForEach(0..<2, id: \.self) { _ in
                Capsule()
                    .fill(LinearGradient(colors: [Cor.base, Cor.contorno], startPoint: .top, endPoint: .bottom))
                    .frame(width: largura * 0.2, height: largura * 0.13)
            }
        }
    }

    // MARK: - Cara

    private func cara(largura: CGFloat, altura: CGFloat, t: Double) -> some View {
        let w = largura
        let olho = CGSize(width: w * 0.17, height: w * (estado == .atento ? 0.24 : 0.215))
        // Pestaneja a cada ~4 s, e às vezes duas vezes seguidas.
        let ciclo = t.truncatingRemainder(dividingBy: 4.3)
        let fechado = !parado && (ciclo < 0.12 || (Int(t / 4.3) % 3 == 0 && (0.24..<0.36).contains(ciclo)))
        let olhar: CGSize = estado == .aPensar
            ? CGSize(width: w * 0.03, height: -w * 0.04)
            : CGSize(width: sin(t * 0.5) * w * 0.012, height: 0)

        return ZStack {
            // Bochechas
            HStack(spacing: w * 0.36) {
                bochecha(w)
                bochecha(w)
            }
            .offset(y: altura * 0.12)

            // Olhos
            HStack(spacing: w * 0.17) {
                ForEach(0..<2, id: \.self) { _ in
                    if estado == .contente {
                        ArcoDeOlho()
                            .stroke(Cor.olho, style: StrokeStyle(lineWidth: max(1, w * 0.04), lineCap: .round))
                            .frame(width: olho.width * 1.1, height: olho.height * 0.42)
                    } else {
                        olhoAberto(olho, w: w)
                            .scaleEffect(y: fechado ? 0.08 : 1)
                            .offset(olhar)
                    }
                }
            }
            .offset(y: -altura * 0.02)
            .animation(.easeOut(duration: 0.12), value: fechado)

            // Boca
            Group {
                if estado == .aPensar {
                    Ellipse()
                        .fill(Cor.olho)
                        .frame(width: w * 0.06, height: w * 0.07)
                } else {
                    Sorriso(aberto: estado == .contente)
                        .fill(estado == .contente ? Cor.olho : .clear)
                        .overlay {
                            Sorriso(aberto: estado == .contente)
                                .stroke(Cor.olho, style: StrokeStyle(lineWidth: max(0.8, w * 0.028), lineCap: .round, lineJoin: .round))
                        }
                        .frame(width: w * (estado == .contente ? 0.16 : 0.12), height: w * (estado == .contente ? 0.08 : 0.04))
                }
            }
            .offset(y: altura * 0.14)
        }
        .offset(y: altura * 0.06)
        .animation(.smooth(duration: 0.25), value: estado)
    }

    private func olhoAberto(_ tamanho: CGSize, w: CGFloat) -> some View {
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [Cor.iris, Cor.olho],
                    center: UnitPoint(x: 0.5, y: 0.75),
                    startRadius: 0, endRadius: tamanho.height * 0.6
                )
            )
            .frame(width: tamanho.width, height: tamanho.height)
            .overlay(alignment: .topTrailing) {
                // O brilho que dá vida ao olhar.
                Circle()
                    .fill(.white)
                    .frame(width: tamanho.width * 0.42)
                    .offset(x: -tamanho.width * 0.12, y: tamanho.height * 0.12)
            }
            .overlay(alignment: .bottomLeading) {
                Circle()
                    .fill(.white.opacity(0.8))
                    .frame(width: tamanho.width * 0.18)
                    .offset(x: tamanho.width * 0.22, y: -tamanho.height * 0.16)
            }
    }

    private func bochecha(_ w: CGFloat) -> some View {
        Ellipse()
            .fill(Cor.bochecha.opacity(estado == .contente ? 0.75 : 0.55))
            .frame(width: w * 0.16, height: w * 0.09)
            .blur(radius: w * 0.025)
    }

    // MARK: - Estrela

    private func estrela(_ t: Double) -> some View {
        let pensa = estado == .aPensar
        let pulso = pensa ? 1 + sin(t * 6) * 0.14 : 1 + sin(t * 1.6) * 0.05
        return Image(systemName: "sparkle")
            .font(.system(size: lado * 0.24, weight: .semibold))
            .foregroundStyle(Tema.ouroDasMoedas)
            .shadow(color: Cor.brilho.opacity(pensa ? 0.9 : 0.55), radius: lado * (pensa ? 0.08 : 0.05))
            .scaleEffect(pulso)
            .rotationEffect(.degrees(sin(t * 1.1) * 8), anchor: .bottom)
    }

    // MARK: - Cores

    /// A Lumi é luz: as mesmas cores no claro e no escuro.
    private enum Cor {
        static let topo = Color(red: 1.00, green: 0.98, blue: 0.93)
        static let meio = Color(red: 1.00, green: 0.91, blue: 0.72)
        static let base = Color(red: 0.95, green: 0.74, blue: 0.42)
        static let contorno = Color(red: 0.82, green: 0.56, blue: 0.26)
        static let olho = Color(red: 0.23, green: 0.13, blue: 0.06)
        static let iris = Color(red: 0.55, green: 0.30, blue: 0.10)
        static let bochecha = Color(red: 0.98, green: 0.55, blue: 0.50)
        static let brilho = Color(red: 1.00, green: 0.80, blue: 0.40)
        static let sombra = Color(red: 0.35, green: 0.22, blue: 0.10)
    }
}

/// O corpo: estreito e redondo em cima, largo e assente em baixo.
private struct FormaDaLumi: Shape {
    func path(in r: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
        }
        var path = Path()
        path.move(to: p(0.5, 0.0))
        path.addCurve(to: p(0.98, 0.64), control1: p(0.80, 0.0), control2: p(0.98, 0.32))
        path.addCurve(to: p(0.5, 1.0), control1: p(0.98, 0.92), control2: p(0.76, 1.0))
        path.addCurve(to: p(0.02, 0.64), control1: p(0.24, 1.0), control2: p(0.02, 0.92))
        path.addCurve(to: p(0.5, 0.0), control1: p(0.02, 0.32), control2: p(0.20, 0.0))
        path.closeSubpath()
        return path
    }
}

/// Os olhos contentes: um "^" redondo.
private struct ArcoDeOlho: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.maxY))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.9))
        return path
    }
}

/// A boca: uma curva pequena; contente, abre-se em meia-lua.
private struct Sorriso: Shape {
    var aberto: Bool

    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.minY))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * (aberto ? 1.9 : 1.6)))
        if aberto { path.closeSubpath() }
        return path
    }
}

#Preview("Personagem da Lumi") {
    VStack(spacing: 32) {
        HStack(spacing: 24) {
            PersonagemDaLumi(lado: 30)
            PersonagemDaLumi(lado: 40, estado: .aPensar)
            PersonagemDaLumi(lado: 56, estado: .contente)
        }
        HStack(spacing: 24) {
            PersonagemDaLumi(lado: 120)
            PersonagemDaLumi(lado: 120, estado: .aPensar)
        }
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Tema.fundo)
}

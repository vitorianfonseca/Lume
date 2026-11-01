import SwiftUI
import UIKit

/// A Lumi da conversa, em 3D como os outros objetos da app (o frasco, o
/// cadeado…): quatro imagens renderizadas — `Lumi3D-repouso`,
/// `Lumi3D-piscar`, `Lumi3D-pensar` e `Lumi3D-contente`, PNG com fundo
/// transparente — a que a SwiftUI dá vida: respira, balança, pestaneja,
/// salta e muda de expressão. O desenho à mão (Canvas) saiu: ela achou-o
/// feio, e arte em código nunca chega a uma ilustração.
///
/// Enquanto as imagens não estiverem no catálogo, mostra o selo das
/// estrelas douradas (`SeloDaLumi`).
struct PersonagemDaLumi: View {
    var lado: CGFloat = 48
    var estado: SeloDaLumi.Estado = .repouso
    /// Muda de fora para um pulo.
    var celebrar = 0
    /// Nas falas antigas da conversa fica quieta.
    var animado = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private var parado: Bool { reduzirMovimento || !animado }

    /// As imagens já estão no catálogo?
    private static let temImagens = UIImage(named: "Lumi3D-repouso") != nil

    var body: some View {
        if Self.temImagens {
            TimelineView(.animation(paused: parado)) { contexto in
                figura(parado ? 0.6 : contexto.date.timeIntervalSinceReferenceDate)
            }
            .frame(width: lado, height: lado)
            .phaseAnimator([0.0, -0.18, 0.0], trigger: celebrar) { vista, salto in
                vista.offset(y: salto * lado)
            } animation: { _ in .spring(duration: 0.26, bounce: 0.4) }
            .accessibilityHidden(true)
        } else {
            SeloDaLumi(lado: lado, estado: estado, celebrar: celebrar, animado: animado)
        }
    }

    // MARK: - Movimento

    private func figura(_ t: Double) -> some View {
        let respira = parado ? 0 : sin(t * 2.0) * 0.02
        let (altura, esmaga) = salto(t)
        let inclinacao = parado ? 0 : estado == .aPensar ? -5 + sin(t * 0.9) * 1.2 : sin(t * 0.9) * 2.2

        return ZStack(alignment: .bottom) {
            // A sombra no chão encolhe quando ela sobe.
            Ellipse()
                .fill(Color.black.opacity(0.16 - altura))
                .frame(width: lado * (0.56 - altura * 2), height: lado * 0.07)
                .blur(radius: lado * 0.025)

            ZStack {
                ForEach(Imagem.allCases, id: \.self) { imagem in
                    Image(imagem.rawValue)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .opacity(imagem == imagemAtual(t) ? 1 : 0)
                }
            }
            .animation(.easeInOut(duration: 0.18), value: estado)
            .padding(lado * 0.04)
            .scaleEffect(x: 1 - respira * 0.6 + esmaga * 0.8, y: 1 + respira - esmaga, anchor: .bottom)
            .rotationEffect(.degrees(inclinacao), anchor: .bottom)
            .offset(y: -lado * (0.02 + altura))
        }
        .frame(width: lado, height: lado, alignment: .bottom)
    }

    private enum Imagem: String, CaseIterable {
        case repouso = "Lumi3D-repouso"
        case piscar = "Lumi3D-piscar"
        case pensar = "Lumi3D-pensar"
        case contente = "Lumi3D-contente"
    }

    private func imagemAtual(_ t: Double) -> Imagem {
        switch estado {
        case .aPensar: return .pensar
        case .contente: return .contente
        case .repouso, .atento: return aPiscar(t) ? .piscar : .repouso
        }
    }

    /// Pestaneja a cada ~4 s, e às vezes duas vezes seguidas.
    private func aPiscar(_ t: Double) -> Bool {
        guard !parado else { return false }
        let ciclo = t.truncatingRemainder(dividingBy: 4.1)
        return ciclo < 0.12 || (Int(t / 4.1) % 3 == 0 && (0.24..<0.36).contains(ciclo))
    }

    /// Saltinhos quando está contente: sobe, cai, encolhe ao aterrar, pausa.
    private func salto(_ t: Double) -> (altura: CGFloat, esmaga: CGFloat) {
        guard estado == .contente, !parado else { return (0, 0) }
        let fase = (t * 0.9).truncatingRemainder(dividingBy: 1)
        if fase < 0.32 { return (CGFloat(sin(fase / 0.32 * .pi)) * 0.07, 0) }
        if fase < 0.46 { return (0, CGFloat(sin((fase - 0.32) / 0.14 * .pi)) * 0.06) }
        return (0, 0)
    }
}

#Preview("Personagem da Lumi") {
    VStack(spacing: 32) {
        HStack(spacing: 24) {
            PersonagemDaLumi(lado: 34)
            PersonagemDaLumi(lado: 44, estado: .aPensar)
            PersonagemDaLumi(lado: 56, estado: .contente)
        }
        PersonagemDaLumi(lado: 140)
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Tema.fundo)
}

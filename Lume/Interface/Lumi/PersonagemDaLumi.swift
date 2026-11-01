import SwiftUI
import UIKit

/// A Lumi, em 3D como os outros objetos da app (o frasco, o cadeado…): a
/// cara de pérola envolta na fita dourada da Lume. Uma imagem renderizada
/// por estado — `Lumi3D-repouso` (obrigatória), e, se existirem,
/// `Lumi3D-piscar`, `Lumi3D-pensar` e `Lumi3D-contente`; as que faltam
/// usam a de repouso. A SwiftUI dá-lhe vida: flutua, balança, a sombra
/// respira por baixo, e cada estado tem o seu gesto.
///
/// Enquanto não houver imagem no catálogo, mostra o selo das estrelas
/// douradas (`SeloDaLumi`).
struct PersonagemDaLumi: View {
    var lado: CGFloat = 48
    var estado: SeloDaLumi.Estado = .repouso
    /// Muda de fora para um pulo.
    var celebrar = 0
    /// Nas falas antigas da conversa fica quieta.
    var animado = true
    /// Sem a sombra no chão (ex.: a flutuar por cima da barra, já com sombra própria).
    var comSombra = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private var parado: Bool { reduzirMovimento || !animado }

    private static func existe(_ imagem: Imagem) -> Bool { UIImage(named: imagem.rawValue) != nil }
    private static let disponiveis = Set(Imagem.allCases.filter(existe))

    var body: some View {
        if Self.disponiveis.contains(.repouso) {
            TimelineView(.animation(paused: parado)) { contexto in
                figura(parado ? 0 : contexto.date.timeIntervalSinceReferenceDate)
            }
            .frame(width: lado, height: lado)
            .phaseAnimator([0.0, -0.2, 0.0], trigger: celebrar) { vista, salto in
                vista.offset(y: salto * lado).scaleEffect(1 + abs(salto) * 0.4)
            } animation: { _ in .spring(duration: 0.28, bounce: 0.45) }
            .accessibilityHidden(true)
        } else {
            SeloDaLumi(lado: lado, estado: estado, celebrar: celebrar, animado: animado)
        }
    }

    // MARK: - Movimento

    private func figura(_ t: Double) -> some View {
        let pensa = estado == .aPensar
        // Flutua: sobe e desce devagar; a pensar, ainda mais devagar.
        let flutua = parado ? 0 : sin(t * (pensa ? 1.0 : 1.6)) * 0.03
        let (salto, esmaga) = saltinho(t)
        let altura = flutua + salto
        let inclinacao = parado ? 0
            : pensa ? -8 + sin(t * 0.8) * 2
            : sin(t * 0.8) * 3 + (estado == .contente ? sin(t * 9) * 2 : 0)
        let escala = (estado == .atento ? 1.06 : 1.0) * (1 + (parado ? 0 : sin(t * 2.0) * 0.012))

        return ZStack(alignment: .bottom) {
            if comSombra {
                // A sombra encolhe e clareia quando ela sobe.
                Ellipse()
                    .fill(Color.black.opacity(0.13 - altura * 0.8))
                    .frame(width: lado * (0.5 - altura * 1.5), height: lado * 0.06)
                    .blur(radius: lado * 0.03)
            }

            ZStack {
                // A pensar, a fita acende-se por trás.
                Circle()
                    .fill(Color(red: 1, green: 0.82, blue: 0.45))
                    .blur(radius: lado * 0.16)
                    .scaleEffect(0.7)
                    .opacity(pensa ? 0.35 + (parado ? 0 : sin(t * 3.2) * 0.2) : 0)
                ForEach(Imagem.allCases, id: \.self) { imagem in
                    if Self.disponiveis.contains(imagem) {
                        Image(imagem.rawValue)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .opacity(imagem == imagemAtual(t) ? 1 : 0)
                    }
                }
            }
            .animation(.easeInOut(duration: 0.3), value: pensa)
            .animation(.easeInOut(duration: 0.18), value: estado)
            .padding(lado * (comSombra ? 0.08 : 0.02))
            .scaleEffect(x: escala + esmaga * 0.7, y: escala - esmaga)
            .rotationEffect(.degrees(inclinacao))
            .offset(y: -lado * (comSombra ? 0.04 + altura : altura))
        }
        .frame(width: lado, height: lado, alignment: comSombra ? .bottom : .center)
    }

    private enum Imagem: String, CaseIterable {
        case repouso = "Lumi3D-repouso"
        case piscar = "Lumi3D-piscar"
        case pensar = "Lumi3D-pensar"
        case contente = "Lumi3D-contente"
    }

    /// A imagem do estado; se não existir, a de repouso.
    private func imagemAtual(_ t: Double) -> Imagem {
        let desejada: Imagem = switch estado {
        case .aPensar: .pensar
        case .contente: .contente
        case .repouso, .atento: aPiscar(t) ? .piscar : .repouso
        }
        return Self.disponiveis.contains(desejada) ? desejada : .repouso
    }

    /// Pestaneja a cada ~4 s, e às vezes duas vezes seguidas.
    private func aPiscar(_ t: Double) -> Bool {
        guard !parado else { return false }
        let ciclo = t.truncatingRemainder(dividingBy: 4.1)
        return ciclo < 0.12 || (Int(t / 4.1) % 3 == 0 && (0.24..<0.36).contains(ciclo))
    }

    /// Saltinhos quando está contente: sobe, cai, encolhe, pausa.
    private func saltinho(_ t: Double) -> (altura: CGFloat, esmaga: CGFloat) {
        guard estado == .contente, !parado else { return (0, 0) }
        let fase = (t * 0.9).truncatingRemainder(dividingBy: 1)
        if fase < 0.32 { return (CGFloat(sin(fase / 0.32 * .pi)) * 0.07, 0) }
        if fase < 0.46 { return (0, CGFloat(sin((fase - 0.32) / 0.14 * .pi)) * 0.05) }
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

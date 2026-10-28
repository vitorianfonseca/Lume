import SwiftUI

extension Notification.Name {
    /// Algo correu bem (um registo guardado, um objetivo reforçado): a Lumi
    /// que estiver à vista dá um pulo de contente.
    static let lumiCelebra = Notification.Name("lumiCelebra")
}

/// A Lumi: uma bola de ouro polido, no estilo dos ícones dourados, com
/// "IA" gravado a branco. Sem cara nem corpo, mexe-se como um objeto a
/// sério: respira devagar, um brilho corre-lhe à volta (mais depressa a
/// pensar) e, contente, dá um pulo. Tudo desenhado aqui, sem imagens,
/// para ficar nítida em qualquer tamanho e não pesar.
struct OrbeDaLumi: View {
    enum Estado { case repouso, atento, aPensar, contente }

    var lado: CGFloat = 48
    var estado: Estado = .repouso
    /// Muda de fora para um pulo (ex.: guardaste uma despesa).
    var celebrar = 0
    /// Muda de fora a cada toque: encolhe e o brilho dá uma volta.
    var toque = 0
    /// Nas falas antigas da conversa fica quieta (e não gasta nada).
    var animado = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var volta: Double = 0

    // A paleta dos ícones dourados: claro em cima à esquerda, bronze em baixo.
    private static let ouroClaro = Color(red: 0.98, green: 0.90, blue: 0.70)
    private static let ouro = Color(red: 0.87, green: 0.69, blue: 0.40)
    private static let bronze = Color(red: 0.62, green: 0.40, blue: 0.17)
    private static let bronzeEscuro = Color(red: 0.40, green: 0.24, blue: 0.08)
    /// O branco quente dos símbolos dos ícones.
    private static let marfim = Color(red: 0.99, green: 0.97, blue: 0.92)

    private var parado: Bool { reduzirMovimento || !animado }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: parado)) { contexto in
            let t = parado ? 0 : contexto.date.timeIntervalSinceReferenceDate
            esfera(t)
                .scaleEffect(respiracao(t))
        }
        .frame(width: lado, height: lado)
        .phaseAnimator([1.0, 1.16, 0.94, 1.0], trigger: celebrar) { vista, escala in
            vista.scaleEffect(escala)
        } animation: { _ in .spring(duration: 0.24, bounce: 0.45) }
        .phaseAnimator([1.0, 0.88, 1.06, 1.0], trigger: toque) { vista, escala in
            vista.scaleEffect(escala)
        } animation: { _ in .spring(duration: 0.18, bounce: 0.5) }
        .onChange(of: toque) {
            guard !parado else { return }
            withAnimation(.easeOut(duration: 0.7)) { volta += 360 }
        }
        .onChange(of: celebrar) {
            guard !parado else { return }
            withAnimation(.easeOut(duration: 0.9)) { volta += 360 }
        }
        .accessibilityHidden(true)
    }

    /// Respira 2 %; a pensar, pulsa um pouco mais depressa.
    private func respiracao(_ t: Double) -> CGFloat {
        guard !parado else { return 1 }
        let ritmo = estado == .aPensar ? 4.2 : 1.6
        let amplitude = estado == .aPensar ? 0.035 : 0.018
        return 1 + amplitude * sin(t * ritmo)
    }

    /// O brilho do rebordo dá uma volta a cada 6 s; a pensar, a cada 1,4 s.
    private func anguloDoBrilho(_ t: Double) -> Double {
        let periodo: Double = switch estado {
        case .aPensar: 1.4
        case .atento: 3.5
        default: 6
        }
        return (t / periodo).truncatingRemainder(dividingBy: 1) * 360 + volta
    }

    private func esfera(_ t: Double) -> some View {
        let angulo = anguloDoBrilho(t)
        return ZStack {
            // O corpo: luz de cima à esquerda, a escurecer para o bronze.
            Circle()
                .fill(RadialGradient(
                    colors: [Self.ouroClaro, Self.ouro, Self.bronze, Self.bronzeEscuro],
                    center: UnitPoint(x: 0.34, y: 0.28),
                    startRadius: 0, endRadius: lado * 0.78
                ))
            // O rebordo polido, com um reflexo que corre à volta.
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [Self.bronze, Self.ouroClaro, .white.opacity(0.95), Self.ouroClaro, Self.bronze, Self.bronzeEscuro, Self.bronze],
                        center: .center,
                        angle: .degrees(angulo)
                    ),
                    lineWidth: max(1.5, lado * 0.06)
                )
            // O chanfro por dentro do rebordo, como nos ícones.
            Circle()
                .inset(by: lado * 0.075)
                .strokeBorder(
                    LinearGradient(colors: [Self.bronzeEscuro.opacity(0.55), Self.ouroClaro.opacity(0.7)], startPoint: .top, endPoint: .bottom),
                    lineWidth: max(0.5, lado * 0.015)
                )
            // O reflexo de cima, suave.
            Ellipse()
                .fill(.white.opacity(0.55))
                .frame(width: lado * 0.46, height: lado * 0.22)
                .rotationEffect(.degrees(-28))
                .offset(x: -lado * 0.14, y: -lado * 0.24)
                .blur(radius: lado * 0.05)
            // A luz que volta do chão, em baixo.
            Ellipse()
                .fill(Self.ouroClaro.opacity(0.35))
                .frame(width: lado * 0.5, height: lado * 0.14)
                .offset(y: lado * 0.33)
                .blur(radius: lado * 0.04)
            Text(verbatim: "IA")
                .font(.system(size: lado * 0.34, weight: .bold, design: .rounded))
                .tracking(lado * 0.01)
                .foregroundStyle(Self.marfim)
                // Gravado: sombra de bronze por baixo, luz por cima.
                .shadow(color: Self.bronzeEscuro.opacity(0.55), radius: lado * 0.01, y: lado * 0.022)
                .shadow(color: .white.opacity(0.5), radius: 0, y: -lado * 0.008)
        }
        .compositingGroup()
        // Um halo dourado só enquanto pensa.
        .shadow(color: Self.ouro.opacity(estado == .aPensar ? 0.55 : 0), radius: lado * 0.18)
        .shadow(color: Self.bronzeEscuro.opacity(0.25), radius: lado * 0.06, y: lado * 0.04)
    }
}

/// A Lumi em grande, para tocar: reage ao toque e diz uma frase num balão
/// (às vezes com os teus números).
struct OrbeInterativo: View {
    var estado: OrbeDaLumi.Estado = .repouso
    var lado: CGFloat = 96
    /// O que pode dizer quando se lhe toca (além das frases de sempre).
    var frases: [String] = []
    /// Um facto do momento, com dados reais (ex.: onde gastas mais).
    var frase: (() -> String?)?

    @State private var toques = 0
    @State private var balao: String?
    @State private var esconder: Task<Void, Never>?
    @State private var ditas: [String] = []

    private static let deSempre = [
        String(localized: "Olá! Toca-me quando quiseres, estou sempre por aqui."),
        String(localized: "Pergunta-me «onde posso poupar?» e eu vou ver."),
        String(localized: "Pequenas compras somadas são muitas vezes o maior gasto do mês."),
        String(localized: "Guarda as faturas no banco de documentos e eu encontro-as por ti."),
    ]

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                if let balao {
                    Text(balao)
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.tinta)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Tema.separador))
                        .sombraDeCartao()
                        .frame(maxWidth: 280)
                        .transition(.scale(scale: 0.85, anchor: .bottom).combined(with: .opacity))
                        .id(balao)
                }
            }
            .frame(minHeight: 48, alignment: .bottom)

            OrbeDaLumi(lado: lado, estado: estado, toque: toques)
                .contentShape(Circle())
                .onTapGesture { tocar() }
                .accessibilityElement()
                .accessibilityLabel("Lumi")
                .accessibilityHint("Toca para a Lumi dizer alguma coisa")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { tocar() }
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: toques)
        .animation(.spring(duration: 0.35, bounce: 0.3), value: balao)
    }

    private func tocar() {
        toques += 1
        balao = proximaFrase()
        esconder?.cancel()
        esconder = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled else { return }
            balao = nil
        }
    }

    /// Um facto real de duas em duas vezes; o resto sem repetir seguido.
    private func proximaFrase() -> String {
        if toques % 2 == 1, let facto = frase?(), !ditas.suffix(1).contains(facto) {
            ditas.append(facto)
            return facto
        }
        let todas = frases + Self.deSempre
        let novas = todas.filter { !ditas.suffix(3).contains($0) }
        let escolhida = (novas.isEmpty ? todas : novas).randomElement() ?? Self.deSempre[0]
        ditas.append(escolhida)
        return escolhida
    }
}

#Preview("Lumi") {
    VStack(spacing: 28) {
        HStack(spacing: 20) {
            OrbeDaLumi(lado: 30)
            OrbeDaLumi(lado: 50)
            OrbeDaLumi(lado: 50, estado: .aPensar)
            OrbeDaLumi(lado: 96, estado: .atento)
        }
        OrbeInterativo()
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Tema.fundo)
}

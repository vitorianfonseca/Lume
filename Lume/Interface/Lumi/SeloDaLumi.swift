import SwiftUI

extension Notification.Name {
    /// Algo correu bem (um registo guardado, um objetivo reforçado): a Lumi
    /// que estiver à vista dá um pulo de contente.
    static let lumiCelebra = Notification.Name("lumiCelebra")
}

/// A Lumi: o mesmo mosaico de ouro polido dos ícones dourados (a mesma
/// imagem de base), com o ✦ da IA em marfim. Mexe-se como os ícones
/// mexeriam: um reflexo de luz passa-lhe por cima de vez em quando; a
/// pensar, passa mais vezes e o ✦ pulsa; contente, dá um pulo.
struct SeloDaLumi: View {
    enum Estado { case repouso, atento, aPensar, contente }

    var lado: CGFloat = 48
    var estado: Estado = .repouso
    /// Muda de fora para um pulo (ex.: guardaste uma despesa).
    var celebrar = 0
    /// Muda de fora a cada toque: encolhe e o reflexo passa.
    var toque = 0
    /// Nas falas antigas da conversa fica quieta (e não gasta nada).
    var animado = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var reflexoExtra: Double = 0

    private var parado: Bool { reduzirMovimento || !animado }

    var body: some View {
        ZStack {
            Image("IconeCategoria-vazio")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
            Image(systemName: "sparkles")
                .font(.system(size: lado * 0.42, weight: .bold))
                .foregroundStyle(LinearGradient(
                    colors: [Color(hex: "FFFBF2"), Color(hex: "EBDDC4")],
                    startPoint: .top, endPoint: .bottom
                ))
                .shadow(color: Color(hex: "8A5A12").opacity(0.9), radius: 0.4)
                .shadow(color: Color(hex: "6F4508").opacity(0.45), radius: 0.8, y: 0.8)
                .symbolEffect(.pulse, options: .repeating, isActive: estado == .aPensar && !parado)
                .symbolEffect(.bounce, options: .speed(1.4), value: celebrar)
            if !parado {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { contexto in
                    reflexo(contexto.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .frame(width: lado, height: lado)
        .shadow(color: Tema.sombraDoOuro.opacity(estado == .aPensar ? 0.5 : 0.18), radius: estado == .aPensar ? lado * 0.16 : 2, y: 1)
        .animation(.smooth(duration: 0.4), value: estado)
        .phaseAnimator([1.0, 1.14, 0.95, 1.0], trigger: celebrar) { vista, escala in
            vista.scaleEffect(escala)
        } animation: { _ in .spring(duration: 0.24, bounce: 0.45) }
        .phaseAnimator([1.0, 0.88, 1.05, 1.0], trigger: toque) { vista, escala in
            vista.scaleEffect(escala)
        } animation: { _ in .spring(duration: 0.18, bounce: 0.5) }
        .onChange(of: toque) { reflexoExtra = Date.now.timeIntervalSinceReferenceDate }
        .onChange(of: celebrar) { reflexoExtra = Date.now.timeIntervalSinceReferenceDate }
        .accessibilityHidden(true)
    }

    /// Uma faixa de luz que atravessa o mosaico na diagonal, recortada pela
    /// forma dele. Em repouso passa de 7 em 7 s; atenta, de 3 em 3; a
    /// pensar, sem parar. Um toque ou um pulo fazem-na passar já.
    private func reflexo(_ t: Double) -> some View {
        let periodo: Double = switch estado {
        case .aPensar: 1.3
        case .atento: 3
        default: 7
        }
        let travessia = 0.9
        let desdeOToque = t - reflexoExtra
        let fase = desdeOToque >= 0 && desdeOToque < travessia
            ? desdeOToque / travessia
            : t.truncatingRemainder(dividingBy: periodo) / travessia
        let posicao = fase <= 1 ? -1.2 + fase * 2.4 : 9
        return LinearGradient(
            colors: [.clear, .white.opacity(0.55), .clear],
            startPoint: .leading, endPoint: .trailing
        )
        .frame(width: lado * 0.35, height: lado * 1.6)
        .rotationEffect(.degrees(25))
        .offset(x: lado * posicao * 0.5)
        .blendMode(.plusLighter)
        .frame(width: lado, height: lado)
        .mask {
            Image("IconeCategoria-vazio")
                .resizable()
                .scaledToFit()
        }
        .allowsHitTesting(false)
    }
}

/// A Lumi em grande, para tocar: reage ao toque e diz uma frase num balão
/// (às vezes com os teus números).
struct SeloInterativo: View {
    var estado: SeloDaLumi.Estado = .repouso
    var lado: CGFloat = 88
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

            SeloDaLumi(lado: lado, estado: estado, toque: toques)
                .contentShape(RoundedRectangle(cornerRadius: lado * 0.25, style: .continuous))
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
            SeloDaLumi(lado: 30)
            SeloDaLumi(lado: 50)
            SeloDaLumi(lado: 50, estado: .aPensar)
            SeloDaLumi(lado: 88, estado: .atento)
        }
        SeloInterativo()
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Tema.fundo)
}

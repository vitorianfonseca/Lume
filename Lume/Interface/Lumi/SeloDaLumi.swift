import SwiftUI

extension Notification.Name {
    /// Algo correu bem (um registo guardado, um objetivo reforçado): a Lumi
    /// que estiver à vista dá um pulo de contente.
    static let lumiCelebra = Notification.Name("lumiCelebra")
}

/// A Lumi: uma bola branca, como os cartões, com as estrelas da IA em
/// ouro polido (o mesmo ouro das moedas). As estrelas é que mexem:
/// cintilam devagar sozinhas, pulsam a pensar e saltam de contentes.
struct SeloDaLumi: View {
    enum Estado { case repouso, atento, aPensar, contente }

    var lado: CGFloat = 48
    var estado: Estado = .repouso
    /// Muda de fora para um pulo (ex.: guardaste uma despesa).
    var celebrar = 0
    /// Muda de fora a cada toque: encolhe e as estrelas saltam.
    var toque = 0
    /// Nas falas antigas da conversa fica quieta.
    var animado = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private var parado: Bool { reduzirMovimento || !animado }

    var body: some View {
        Image(systemName: "sparkles")
            .font(.system(size: lado * 0.5, weight: .semibold))
            .foregroundStyle(Tema.ouroDasMoedas)
            .shadow(color: Tema.sombraDoOuro.opacity(0.35), radius: 0.5, y: 0.6)
            // Sozinhas, as estrelas respiram (só no tamanho, sem perder a
            // cor); a pensar, pulsam depressa.
            .symbolEffect(.breathe.plain, options: .repeating.speed(0.6), isActive: !parado && estado != .aPensar)
            .symbolEffect(.pulse, options: .repeating.speed(1.6), isActive: !parado && estado == .aPensar)
            .symbolEffect(.bounce, options: .speed(1.4), value: celebrar + toque)
            .frame(width: lado, height: lado)
            .background(Tema.superficie, in: Circle())
            .overlay {
                Circle().strokeBorder(estado == .aPensar ? Tema.dourado.opacity(0.6) : Tema.separador, lineWidth: estado == .aPensar ? 1.2 : 1)
            }
            .sombraDeCartao()
            .animation(.smooth(duration: 0.3), value: estado)
            .phaseAnimator([1.0, 1.14, 0.95, 1.0], trigger: celebrar) { vista, escala in
                vista.scaleEffect(escala)
            } animation: { _ in .spring(duration: 0.24, bounce: 0.45) }
            .phaseAnimator([1.0, 0.9, 1.05, 1.0], trigger: toque) { vista, escala in
                vista.scaleEffect(escala)
            } animation: { _ in .spring(duration: 0.18, bounce: 0.5) }
            .accessibilityHidden(true)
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
    /// Na conversa, a Lumi com cara (`PersonagemDaLumi`) em vez do selo.
    var comCara = false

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

            Group {
                if comCara {
                    PersonagemDaLumi(lado: lado, estado: estado, celebrar: toques)
                } else {
                    SeloDaLumi(lado: lado, estado: estado, toque: toques)
                }
            }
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

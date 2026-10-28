import SwiftUI

/// A Lumi, a mascote da Lume: uma chama de ouro com cara. Ganha vida pelos
/// 12 desenhos da folha de sprites (Assets → Mascote, "Lumi-0…11"), todos
/// alinhados pelo corpo — a imagem nunca se desloca nem muda de tamanho,
/// mexem-se só os olhos, a boca e os braços, como se estivesse viva.
struct MascoteLumi: View {
    enum Humor: Equatable {
        /// Quieta: pisca os olhos de vez em quando e mexe um braço.
        case repouso
        /// Acena e sorri, uma vez, e depois fica em repouso.
        case ola
        /// Mão na bochecha, a pensar.
        case aPensar
        /// Ri-se e pisca o olho, uma vez, e depois fica em repouso.
        case contente
        /// A ouvir enquanto se escreve: pisca mais, sorri de vez em quando.
        case atenta
        /// Um só desenho, sem animação (para listas com muitas Lumis).
        case parada
    }

    var humor: Humor = .repouso
    var altura: CGFloat = 48
    /// Muda a cada toque: a Lumi reage (ri, pisca o olho ou acena) e volta
    /// ao humor em que estava.
    var toque = 0
    /// Uma expressão pedida de fora (a `LumiViva` combina-a com o movimento
    /// do corpo). Muda o `id` para a repetir.
    var expressao = Expressao()

    /// Uma cara a fazer uma vez, por cima do humor em que está.
    struct Expressao: Equatable {
        enum Tipo: CaseIterable { case rir, piscarOlho, acenar, surpresa, tonta, olharDeLado, pensar, contente }
        var id = 0
        var tipo = Tipo.rir
    }

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var desenho = Desenho.neutro
    @State private var toqueVisto = 0
    @State private var expressaoVista = 0

    private struct Estado: Equatable {
        var humor: Humor
        var toque: Int
        var expressao: Expressao
    }

    var body: some View {
        ZStack {
            Image(desenho.imagem)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .id(desenho)
                .transition(.opacity)
        }
        .frame(width: altura * Self.proporcao, height: altura)
        .accessibilityHidden(true)
        .task(id: Estado(humor: humor, toque: toque, expressao: expressao)) { await animar() }
    }

    /// Largura ÷ altura dos desenhos.
    static let proporcao: CGFloat = 351.0 / 480.0

    // MARK: - Desenhos e sequências

    /// O que cada desenho da folha mostra.
    enum Desenho: Int {
        case neutro = 0, meioPiscar = 1, olhosFechados = 2, acenoAlto = 3
        case boca = 4, maoNaCara = 5, piscarOlho = 6, piscarComMao = 7
        case alegre = 8, riso = 9, bracoEmBaixo = 10, bracoAMeio = 11

        var imagem: String { "Lumi-\(rawValue)" }
    }

    private typealias Passo = (Desenho, Double)

    private static let piscar: [Passo] = [(.meioPiscar, 0.05), (.olhosFechados, 0.08), (.meioPiscar, 0.05), (.neutro, 0)]
    private static let mexerBraco: [Passo] = [(.bracoAMeio, 0.16), (.bracoEmBaixo, 0.9), (.bracoAMeio, 0.16), (.neutro, 0)]
    private static let acenar: [Passo] = [
        (.acenoAlto, 0.2), (.neutro, 0.18), (.acenoAlto, 0.2), (.neutro, 0.18), (.acenoAlto, 0.2),
        (.alegre, 0.7), (.neutro, 0),
    ]
    private static let pensar: [Passo] = [
        (.maoNaCara, 1.1), (.piscarComMao, 0.22), (.maoNaCara, 0.9),
        (.bracoAMeio, 0.3), (.meioPiscar, 0.05), (.olhosFechados, 0.08), (.meioPiscar, 0.05), (.neutro, 0.45),
    ]
    private static let rir: [Passo] = [(.alegre, 0.3), (.riso, 0.5), (.alegre, 0.25), (.piscarOlho, 0.4), (.neutro, 0)]

    /// As caras das expressões pedidas de fora.
    private static func passos(_ tipo: Expressao.Tipo) -> [Passo] {
        switch tipo {
        case .rir: rir
        case .piscarOlho: [(.alegre, 0.15), (.piscarOlho, 0.55), (.alegre, 0.2), (.neutro, 0)]
        case .acenar: acenar
        case .surpresa: [(.olhosFechados, 0.06), (.boca, 0.55), (.alegre, 0.3), (.neutro, 0)]
        case .tonta: [
            (.olhosFechados, 0.15), (.meioPiscar, 0.1), (.olhosFechados, 0.15), (.meioPiscar, 0.1),
            (.boca, 0.35), (.riso, 0.45), (.alegre, 0.3), (.neutro, 0),
        ]
        case .olharDeLado: [(.bracoAMeio, 0.35), (.bracoEmBaixo, 0.5), (.meioPiscar, 0.05), (.neutro, 0)]
        case .pensar: [(.maoNaCara, 0.8), (.piscarComMao, 0.22), (.maoNaCara, 0.5), (.neutro, 0)]
        case .contente: [(.alegre, 0.4), (.riso, 0.45), (.alegre, 0.3), (.piscarOlho, 0.35), (.neutro, 0)]
        }
    }

    /// As reações a um toque, para não ser sempre igual.
    private static let reacoes: [[Passo]] = [
        [(.riso, 0.55), (.alegre, 0.3), (.neutro, 0)],
        [(.alegre, 0.15), (.piscarOlho, 0.5), (.alegre, 0.2), (.neutro, 0)],
        [(.maoNaCara, 0.25), (.piscarComMao, 0.45), (.alegre, 0.3), (.neutro, 0)],
        [(.acenoAlto, 0.18), (.neutro, 0.14), (.acenoAlto, 0.18), (.alegre, 0.4), (.neutro, 0)],
    ]

    private func animar() async {
        guard !reduzirMovimento, humor != .parada else {
            desenho = humor == .contente ? .alegre : (humor == .aPensar ? .maoNaCara : .neutro)
            if toque != toqueVisto { toqueVisto = toque; desenho = .alegre }
            return
        }
        if expressao.id != expressaoVista {
            expressaoVista = expressao.id
            await tocar(Self.passos(expressao.tipo))
            guard !Task.isCancelled else { return }
            if humor == .ola || humor == .contente { await repousar(); return }
        }
        if toque != toqueVisto {
            toqueVisto = toque
            await tocar(Self.reacoes.randomElement() ?? Self.rir)
            guard !Task.isCancelled else { return }
            // Depois de reagir, segue no humor de antes (sem repetir o olá).
            if humor == .ola || humor == .contente { await repousar(); return }
        }
        switch humor {
        case .ola:
            await tocar(Self.acenar)
            await repousar()
        case .contente:
            await tocar(Self.rir)
            await repousar()
        case .aPensar:
            while !Task.isCancelled { await tocar(Self.pensar) }
        case .atenta:
            mostrar(.neutro)
            while !Task.isCancelled {
                await esperar(Double.random(in: 1.2...2.6))
                if Int.random(in: 0..<3) == 0 {
                    await tocar([(.alegre, 0.45), (.neutro, 0)])
                } else {
                    await tocar(Self.piscar)
                }
            }
        case .repouso, .parada:
            await repousar()
        }
    }

    /// Quieta, a piscar os olhos a cada 2,5–5 s; de vez em quando mexe o braço.
    private func repousar() async {
        mostrar(.neutro)
        while !Task.isCancelled {
            await esperar(Double.random(in: 2.5...5))
            if Int.random(in: 0..<4) == 0 {
                await tocar(Self.mexerBraco)
            } else {
                await tocar(Self.piscar)
                // Às vezes, duas piscadelas seguidas — como as pessoas.
                if Int.random(in: 0..<5) == 0 {
                    await esperar(0.12)
                    await tocar(Self.piscar)
                }
            }
        }
    }

    private func tocar(_ passos: [Passo]) async {
        for (proximo, duracao) in passos {
            guard !Task.isCancelled else { return }
            mostrar(proximo)
            if duracao > 0 { await esperar(duracao) }
        }
    }

    /// As piscadelas trocam a seco (são rápidas de mais para um esbatido);
    /// os braços e a boca esbatem-se num instante, para não saltarem.
    private func mostrar(_ proximo: Desenho) {
        guard proximo != desenho else { return }
        let piscadela = [Desenho.meioPiscar, .olhosFechados].contains(proximo) || [Desenho.meioPiscar, .olhosFechados].contains(desenho)
        if piscadela {
            var transacao = Transaction()
            transacao.disablesAnimations = true
            withTransaction(transacao) { desenho = proximo }
        } else {
            withAnimation(.linear(duration: 0.09)) { desenho = proximo }
        }
    }

    private func esperar(_ segundos: Double) async {
        try? await Task.sleep(for: .seconds(segundos))
    }
}

#Preview("Humores") {
    HStack(spacing: 20) {
        MascoteLumi(humor: .repouso, altura: 120)
        MascoteLumi(humor: .ola, altura: 120)
        MascoteLumi(humor: .aPensar, altura: 120)
        MascoteLumi(humor: .contente, altura: 120)
    }
    .padding()
    .background(Tema.fundo)
}

/// A Lumi em grande, para tocar: reage a cada toque, diz uma frase num
/// balão (às vezes com os teus números) e assenta numa sombra suave.
struct MascoteInterativa: View {
    var humor: MascoteLumi.Humor = .repouso
    var altura: CGFloat = 160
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
        String(localized: "Hehe, isso faz cócegas!"),
        String(localized: "Pergunta-me «onde posso poupar?» e eu vou ver."),
        String(localized: "Pequenas compras somadas são muitas vezes o maior gasto do mês."),
        String(localized: "Guarda as faturas no banco de documentos e eu encontro-as por ti."),
    ]

    var body: some View {
        VStack(spacing: 10) {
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
            .frame(minHeight: 56, alignment: .bottom)

            LumiViva(humor: humor, altura: altura, toque: toques)
                .background(alignment: .bottom) {
                    // A sombra no chão: assenta-a, como um objeto a sério.
                    Ellipse()
                        .fill(RadialGradient(colors: [Color.black.opacity(0.16), .clear], center: .center, startRadius: 2, endRadius: altura * 0.3))
                        .frame(width: altura * 0.62, height: altura * 0.09)
                        .offset(y: altura * 0.03)
                }
                .contentShape(Rectangle())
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

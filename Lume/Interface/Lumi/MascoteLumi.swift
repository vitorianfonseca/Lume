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
        /// Um só desenho, sem animação (para listas com muitas Lumis).
        case parada
    }

    var humor: Humor = .repouso
    var altura: CGFloat = 48

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var desenho = Desenho.neutro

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
        .task(id: humor) { await animar() }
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

    private func animar() async {
        guard !reduzirMovimento, humor != .parada else {
            desenho = humor == .contente ? .alegre : (humor == .aPensar ? .maoNaCara : .neutro)
            return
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

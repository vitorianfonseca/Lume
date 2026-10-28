import SwiftUI

extension Notification.Name {
    /// Algo correu bem (um registo guardado, um objetivo reforçado): a Lumi
    /// que estiver à vista dá um salto contente.
    static let lumiCelebra = Notification.Name("lumiCelebra")
}

/// A Lumi com corpo: além das caras da `MascoteLumi`, mexe-se como um
/// bichinho — flutua, olha para os lados inclinando-se, dá saltinhos com
/// encolher e esticar, abana-se, espreguiça-se e, de vez em quando, dá uma
/// pirueta. Cada toque seguido reage mais (riso → pirueta → surpresa →
/// tonta). Tudo são transformações baratas (escala, rotação, deslocamento):
/// nada disto pesa na app.
struct LumiViva: View {
    var humor: MascoteLumi.Humor = .repouso
    var altura: CGFloat = 48
    /// Muda de fora a cada toque (quem a mostra decide o gesto).
    var toque = 0
    /// Muda de fora para um salto contente (ex.: guardaste uma despesa).
    var celebrar = 0
    /// Inclinação extra enquanto é arrastada, em graus.
    var inclinacao: Double = 0
    /// A ser arrastada: fica "levantada", maior e surpreendida.
    var aArrastar = false
    /// Faz coisas sozinha quando ninguém lhe toca.
    var vidaPropria = true

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var flutuar = false
    @State private var deslocamento = CGSize.zero
    @State private var rotacao: Double = 0
    @State private var escala = CGSize(width: 1, height: 1)
    @State private var expressao = MascoteLumi.Expressao()
    @State private var toquesSeguidos = 0
    @State private var ultimoToque = Date.distantPast
    /// Uma ação de cada vez: um toque a meio de uma pirueta espera por ela.
    @State private var ocupada = false

    var body: some View {
        MascoteLumi(humor: humor, altura: altura, expressao: expressao)
            .scaleEffect(x: escala.width * (aArrastar ? 1.08 : 1), y: escala.height * (aArrastar ? 1.08 : 1), anchor: .bottom)
            .rotationEffect(.degrees(rotacao + inclinacao), anchor: .bottom)
            .offset(deslocamento)
            // Flutua sempre, devagar, como se respirasse.
            .offset(y: flutuar && !reduzirMovimento ? -altura * 0.035 : 0)
            .animation(.spring(duration: 0.3, bounce: 0.4), value: aArrastar)
            .animation(.interactiveSpring, value: inclinacao)
            .onAppear {
                guard !reduzirMovimento else { return }
                withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) { flutuar = true }
            }
            .task(id: humor) {
                guard vidaPropria, !reduzirMovimento, humor != .parada, humor != .aPensar else { return }
                await viverSozinha()
            }
            .onChange(of: toque) { reagirAoToque() }
            .onChange(of: celebrar) { Task { await saltar(com: .contente, forca: 1.2) } }
            .onChange(of: aArrastar) { _, agora in
                if agora { fazer(.surpresa) } else { Task { await saltar(com: .rir, forca: 0.6) } }
            }
    }

    // MARK: - Sozinha

    /// De 3,5 em 3,5–7 s faz uma coisa ao acaso, como um bichinho aborrecido.
    private func viverSozinha() async {
        while !Task.isCancelled {
            await esperar(Double.random(in: 3.5...7))
            guard !Task.isCancelled, !ocupada, !aArrastar else { continue }
            switch Int.random(in: 0..<10) {
            case 0...2: await olharDeLado()
            case 3, 4: await saltar(com: .contente, forca: 0.5)
            case 5: await abanar(com: .rir)
            case 6: await acenar()
            case 7: await espreguicar()
            case 8: fazer(.piscarOlho)
            default: await pirueta(com: .contente)
            }
        }
    }

    // MARK: - Toques

    private func reagirAoToque() {
        guard !reduzirMovimento else { fazer(.rir); return }
        let agora = Date.now
        toquesSeguidos = agora.timeIntervalSince(ultimoToque) < 1.6 ? toquesSeguidos + 1 : 1
        ultimoToque = agora
        Task {
            switch toquesSeguidos {
            case 1: await saltar(com: .rir, forca: 1)
            case 2: await pirueta(com: .contente)
            case 3: await abanar(com: .surpresa)
            default:
                // Tantos toques seguidos que fica tonta: duas voltas e cambaleia.
                toquesSeguidos = 0
                await pirueta(com: .tonta, voltas: 2)
                await abanar(com: nil)
            }
        }
    }

    // MARK: - Gestos do corpo

    private func fazer(_ tipo: MascoteLumi.Expressao.Tipo) {
        expressao = MascoteLumi.Expressao(id: expressao.id + 1, tipo: tipo)
    }

    /// Encolhe, salta (esticada), aterra (achatada) e assenta com mola.
    private func saltar(com tipo: MascoteLumi.Expressao.Tipo, forca: Double) async {
        guard !reduzirMovimento else { fazer(tipo); return }
        ocupada = true
        defer { ocupada = false }
        fazer(tipo)
        withAnimation(.easeOut(duration: 0.1)) { escala = CGSize(width: 1.12, height: 0.86) }
        await esperar(0.1)
        withAnimation(.easeOut(duration: 0.22)) {
            escala = CGSize(width: 0.92, height: 1.1)
            deslocamento.height = -altura * 0.3 * forca
        }
        await esperar(0.22)
        withAnimation(.easeIn(duration: 0.16)) {
            escala = CGSize(width: 1, height: 1)
            deslocamento.height = 0
        }
        await esperar(0.16)
        withAnimation(.easeOut(duration: 0.08)) { escala = CGSize(width: 1.1, height: 0.9) }
        await esperar(0.08)
        withAnimation(.spring(duration: 0.4, bounce: 0.5)) { escala = CGSize(width: 1, height: 1) }
    }

    /// Inclina-se e espreita para um dos lados, depois volta.
    private func olharDeLado() async {
        ocupada = true
        defer { ocupada = false }
        let lado: Double = Bool.random() ? 1 : -1
        fazer(.olharDeLado)
        withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
            deslocamento.width = lado * altura * 0.08
            rotacao = lado * 8
        }
        await esperar(1.1)
        withAnimation(.spring(duration: 0.55, bounce: 0.35)) {
            deslocamento.width = 0
            rotacao = 0
        }
        await esperar(0.5)
    }

    /// Abana-se de um lado para o outro, a rir ou surpreendida.
    private func abanar(com tipo: MascoteLumi.Expressao.Tipo?) async {
        ocupada = true
        defer { ocupada = false }
        if let tipo { fazer(tipo) }
        for angulo in [10.0, -9, 7, -5, 3, 0] {
            withAnimation(.easeInOut(duration: 0.09)) { rotacao = angulo }
            await esperar(0.09)
        }
    }

    /// Uma volta inteira (ou mais) com um saltinho, e assenta.
    private func pirueta(com tipo: MascoteLumi.Expressao.Tipo, voltas: Double = 1) async {
        ocupada = true
        defer { ocupada = false }
        fazer(tipo)
        withAnimation(.easeOut(duration: 0.12)) { escala = CGSize(width: 1.08, height: 0.9) }
        await esperar(0.12)
        withAnimation(.spring(duration: 0.55 * voltas, bounce: 0.2)) {
            rotacao += 360 * voltas
            escala = CGSize(width: 1, height: 1)
            deslocamento.height = -altura * 0.18
        }
        await esperar(0.3 * voltas)
        withAnimation(.spring(duration: 0.4, bounce: 0.45)) { deslocamento.height = 0 }
        await esperar(0.3 * voltas)
        // Volta ao zero sem se ver (360° parece igual a 0°).
        var semAnimacao = Transaction()
        semAnimacao.disablesAnimations = true
        withTransaction(semAnimacao) { rotacao = 0 }
    }

    private func acenar() async {
        ocupada = true
        defer { ocupada = false }
        fazer(.acenar)
        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { rotacao = -5 }
        await esperar(1.3)
        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { rotacao = 0 }
    }

    /// Estica-se para cima, a pensar na vida, e volta.
    private func espreguicar() async {
        ocupada = true
        defer { ocupada = false }
        fazer(.pensar)
        withAnimation(.easeInOut(duration: 0.5)) { escala = CGSize(width: 0.94, height: 1.1) }
        await esperar(0.9)
        withAnimation(.spring(duration: 0.5, bounce: 0.4)) { escala = CGSize(width: 1, height: 1) }
        await esperar(0.5)
    }

    private func esperar(_ segundos: Double) async {
        try? await Task.sleep(for: .seconds(segundos))
    }
}

/// A Lumi de perto, só a cara, para o círculo flutuante: o corpo inteiro
/// em 60 pt ficava pequeno e, a saltar, era cortado pelo círculo. Aqui
/// só a cara muda (pisca, ri, pisca o olho, espanta-se).
struct CaraDaLumi: View {
    var lado: CGFloat
    var celebrar = 0
    var aArrastar = false

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var expressao = MascoteLumi.Expressao()

    var body: some View {
        // A cara está a ~53 % da largura e ~55 % da altura do desenho.
        MascoteLumi(humor: .repouso, altura: lado * 2.1, expressao: expressao)
            .offset(x: -lado * 0.06, y: -lado * 0.1)
            .frame(width: lado, height: lado)
            .clipShape(Circle())
            .task {
                guard !reduzirMovimento else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(Double.random(in: 4...8)))
                    guard !aArrastar else { continue }
                    fazer([.piscarOlho, .rir, .contente, .surpresa].randomElement() ?? .piscarOlho)
                }
            }
            .onChange(of: celebrar) { fazer(.contente) }
            .onChange(of: aArrastar) { _, agora in fazer(agora ? .surpresa : .rir) }
    }

    private func fazer(_ tipo: MascoteLumi.Expressao.Tipo) {
        expressao = MascoteLumi.Expressao(id: expressao.id + 1, tipo: tipo)
    }
}

#Preview("Lumi viva") {
    struct Exemplo: View {
        @State private var toques = 0
        var body: some View {
            LumiViva(altura: 160, toque: toques)
                .onTapGesture { toques += 1 }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Tema.fundo)
        }
    }
    return Exemplo()
}

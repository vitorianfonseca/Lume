import SwiftUI

/// Cobre todo o conteúdo quando a Lume está em segundo plano ou bloqueada:
/// nunca os números — é para isto que serve, por isso nunca aparece com
/// animação de entrada (uma transição podia deixar passar um fotograma do
/// que está por baixo). Sair, sim, pode ter uma transição suave: nesse
/// momento já está tudo confirmado. O mesmo tom de marca das boas-vindas.
struct BloqueioView: View {
    /// `true` enquanto se espera a resposta do Face ID — evita mostrar o
    /// botão "Desbloquear" por cima do pedido do sistema, e explica o
    /// pequeno atraso do próprio Face ID com movimento, não um vazio.
    let aAutenticar: Bool
    /// O instante entre o Face ID dizer que sim e o ecrã sair: o anel
    /// fecha-se e o cadeado dá um estalo dourado.
    var aAbrir: Bool = false
    /// Preenchida só depois de uma tentativa falhada (sem código definido).
    let erro: String?
    /// Verdadeiro quando se deve mostrar o teclado do código em vez do
    /// botão do Face ID — por preferência, ou porque o Face ID falhou e
    /// há um código definido como reserva.
    let mostrarTeclado: Bool
    let autenticar: () -> Void
    let verificarCodigo: (String) -> Bool

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    /// A entrada dos elementos (o fundo já está opaco desde o 1.º fotograma,
    /// por isso animar o que está por cima não deixa ver nada por baixo).
    @State private var apareceu = false
    @State private var abanao: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 14) {
                SeloDoCadeado(aEsperar: aAutenticar && !aAbrir, aAbrir: aAbrir)
                    .scaleEffect(apareceu ? 1 : 0.86)
                    .offset(y: apareceu ? 0 : 14)
                    .offset(x: abanao)
                    .accessibilityHidden(true)

                Group {
                    Legenda("Privacidade")

                    Text("A tua Lume,\nsó tua.")
                        .font(Tema.fonte(28, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .opacity(apareceu ? 1 : 0)
                .offset(y: apareceu ? 0 : 8)
            }

            Spacer()

            ZStack {
                if mostrarTeclado {
                    TecladoDeCodigo(titulo: String(localized: "Introduz o código"), aoCompletar: verificarCodigo)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if aAutenticar || aAbrir {
                    HStack(spacing: 8) {
                        Image(systemName: aAbrir ? "checkmark.circle.fill" : "faceid")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(Tema.dourado)
                            .symbolEffect(.pulse, options: .repeating, isActive: !aAbrir && !reduzirMovimento)
                            .contentTransition(.symbolEffect(.replace))
                        Text(aAbrir ? "Desbloqueada" : "A confirmar…")
                            .font(Tema.fonte(13, .medium))
                            .foregroundStyle(Tema.tintaSuave)
                            .contentTransition(.opacity)
                    }
                    .transition(.opacity)
                } else {
                    VStack(spacing: 14) {
                        if let erro, !erro.isEmpty {
                            Text(erro)
                                .font(Tema.fonte(13))
                                .foregroundStyle(Tema.tintaSuave)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 32)
                                .transition(.opacity)
                        }
                        BotaoLume(titulo: "Desbloquear", simbolo: "faceid") { autenticar() }
                            .padding(.horizontal, 48)
                    }
                    .transition(.opacity.combined(with: .offset(y: 10)))
                }
            }
            .frame(minHeight: 60)
            .opacity(apareceu ? 1 : 0)
            .animation(reduzirMovimento ? nil : .smooth(duration: 0.3), value: aAutenticar)
            .animation(reduzirMovimento ? nil : .smooth(duration: 0.3), value: mostrarTeclado)
            .animation(reduzirMovimento ? nil : .smooth(duration: 0.25), value: aAbrir)
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tema.fundo)
        .sensoryFeedback(.success, trigger: aAbrir) { _, novo in novo }
        .sensoryFeedback(.error, trigger: erro) { _, novo in !(novo ?? "").isEmpty }
        .onAppear {
            guard !reduzirMovimento else { apareceu = true; return }
            withAnimation(.spring(duration: 0.55, bounce: 0.25)) { apareceu = true }
        }
        .onChange(of: erro) { _, novo in
            guard !(novo ?? "").isEmpty, !reduzirMovimento else { return }
            // Um "não" com a cabeça, como o ecrã de bloqueio do iPhone.
            Task { @MainActor in
                for x in [12.0, -10, 7, -4, 0] {
                    withAnimation(.spring(duration: 0.08)) { abanao = x }
                    try? await Task.sleep(for: .milliseconds(70))
                }
            }
        }
    }
}

/// O cadeado de ouro com um halo que respira e um anel que corre à volta
/// enquanto o Face ID procura o rosto; ao confirmar, o anel fecha-se, o
/// halo acende e o cadeado dá um pequeno salto.
private struct SeloDoCadeado: View {
    let aEsperar: Bool
    let aAbrir: Bool

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var rodar = false
    @State private var respirar = false

    private let diametro: CGFloat = 196

    var body: some View {
        ZStack {
            // Halo: respira devagar sempre; acende ao abrir.
            Circle()
                .fill(RadialGradient(
                    colors: [Tema.dourado.opacity(aAbrir ? 0.45 : 0.22), Tema.dourado.opacity(0)],
                    center: .center, startRadius: 10, endRadius: diametro * 0.62
                ))
                .frame(width: diametro * 1.25, height: diametro * 1.25)
                .scaleEffect(aAbrir ? 1.18 : (aEsperar && respirar ? 1.06 : 1))

            // Pista do anel, discreta.
            Circle()
                .stroke(Tema.dourado.opacity(aEsperar || aAbrir ? 0.18 : 0), lineWidth: 3)
                .frame(width: diametro, height: diametro)

            // O anel que corre (à espera) e se fecha (ao abrir).
            Circle()
                .trim(from: 0, to: aAbrir ? 1 : (aEsperar ? 0.28 : 0))
                .stroke(
                    // O gradiente cobre só o troço visível (a cauda apaga-se,
                    // a ponta brilha); ao fechar, o anel fica todo dourado.
                    aAbrir
                        ? AnyShapeStyle(Tema.dourado)
                        : AnyShapeStyle(AngularGradient(
                            colors: [Tema.dourado.opacity(0), Tema.dourado],
                            center: .center, startAngle: .zero, endAngle: .degrees(360 * 0.28)
                        )),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .frame(width: diametro, height: diametro)
                .rotationEffect(.degrees(rodar ? 270 : -90))
                .opacity(aEsperar || aAbrir ? 1 : 0)

            Ilustracao(tipo: .cadeado, escala: 1.3)
                .shadow(color: Tema.dourado.opacity(aAbrir ? 0.55 : 0.3), radius: aAbrir ? 30 : 22, y: 10)
                .scaleEffect(aAbrir ? 1.08 : 1)
        }
        .frame(width: diametro * 1.25, height: diametro * 1.05)
        .animation(reduzirMovimento ? nil : .spring(duration: 0.4, bounce: 0.35), value: aAbrir)
        .animation(reduzirMovimento ? nil : .smooth(duration: 0.35), value: aEsperar)
        .onAppear {
            guard !reduzirMovimento else { return }
            withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) { rodar = true }
            if aEsperar { comecarARespirar() }
        }
        // O halo só respira enquanto o Face ID procura — parado, o ecrã
        // fica sereno em vez de pulsar sem razão.
        .onChange(of: aEsperar) { _, agora in
            guard !reduzirMovimento else { return }
            if agora {
                comecarARespirar()
            } else {
                withAnimation(.smooth(duration: 0.3)) { respirar = false }
            }
        }
    }

    private func comecarARespirar() {
        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { respirar = true }
    }
}

#Preview("À espera") {
    BloqueioView(aAutenticar: false, erro: nil, mostrarTeclado: false, autenticar: {}, verificarCodigo: { _ in false })
}

#Preview("A confirmar") {
    BloqueioView(aAutenticar: true, erro: nil, mostrarTeclado: false, autenticar: {}, verificarCodigo: { _ in false })
}

#Preview("A abrir") {
    BloqueioView(aAutenticar: false, aAbrir: true, erro: nil, mostrarTeclado: false, autenticar: {}, verificarCodigo: { _ in false })
}

#Preview("Com erro") {
    BloqueioView(aAutenticar: false, erro: "Não foi possível confirmar quem és.", mostrarTeclado: false, autenticar: {}, verificarCodigo: { _ in false })
}

#Preview("Código") {
    BloqueioView(aAutenticar: false, erro: nil, mostrarTeclado: true, autenticar: {}, verificarCodigo: { $0 == "1234" })
}

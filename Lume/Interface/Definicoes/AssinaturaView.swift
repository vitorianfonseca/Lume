import StoreKit
import SwiftUI

/// O Lume Plus: o que dá, os dois planos e a compra. Abre como folha a
/// partir de qualquer funcionalidade do Plus e do Perfil.
struct AssinaturaView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var loja = LojaDaLume.partilhada
    @State private var escolhido = LumePlus.anual
    @State private var gerir = false

    private var produto: Product? { loja.produtos.first { $0.id == escolhido } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // O × das folhas: à esquerda, concêntrico com o canto, como
                // no `CabecalhoDeEcra`.
                HStack {
                    BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
                    Spacer()
                    BotaoDeExplicacao(titulo: "Lume Plus", pontos: [
                        PontoDeExplicacao("gift", "Sempre grátis", "O essencial é e vai ser sempre grátis."),
                        PontoDeExplicacao("sparkles", "O que o Plus junta", "As ferramentas que vão mais longe."),
                        PontoDeExplicacao("lock.shield", "Sem anúncios, sem servidores", "O Plus ajuda a Lume a continuar assim."),
                    ])
                }
                .padding(.horizontal, Tema.topoDaFolha - Tema.margemDoEcra)

                cabecalho
                    .entrada(0)

                VStack(alignment: .leading, spacing: 18) {
                    ForEach(LumePlus.Funcionalidade.allCases, id: \.self) { funcionalidade in
                        HStack(alignment: .top, spacing: 14) {
                            IconeDourado(simbolo: funcionalidade.simbolo, lado: 40)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(funcionalidade.titulo)
                                    .font(Tema.fonte(15, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                Text(funcionalidade.descricao)
                                    .font(Tema.fonte(13))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cartao()
                .entrada(1)

                Group {
                    if loja.temPlus {
                        jaTens
                            .transition(.cartao)
                    } else {
                        planos
                        rodape
                    }
                }
                .entrada(2)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 32)
        }
        .background(Tema.fundo)
        .toolbar(.hidden, for: .navigationBar)
        .presentationDragIndicator(.visible)
        .task { await loja.comecar() }
        .manageSubscriptionsSheet(isPresented: $gerir)
        .animation(Tema.Movimento.mola, value: loja.temPlus)
        .animation(Tema.Movimento.mola, value: loja.produtos.count)
        .animation(Tema.Movimento.suave, value: loja.erro)
        .sensoryFeedback(.success, trigger: loja.temPlus) { _, novo in novo }
    }

    // MARK: - Partes

    private var cabecalho: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image("SimboloLume")
                .resizable()
                .scaledToFit()
                .frame(width: 54, height: 50)
                .accessibilityHidden(true)
            Text("Lume Plus")
                .font(Tema.fonte(32, .semibold))
                .foregroundStyle(Tema.tinta)
                .accessibilityAddTraits(.isHeader)
            Text("O essencial é sempre grátis. O Plus vai mais longe.")
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tintaSuave)
        }
    }

    @ViewBuilder
    private var planos: some View {
        VStack(spacing: 12) {
            if loja.produtos.isEmpty {
                HStack(spacing: 10) {
                    if loja.aCarregar { ProgressView().tint(Tema.castanho) }
                    Text(loja.aCarregar ? String(localized: "A falar com a App Store…") : String(localized: "Os planos não estão disponíveis agora."))
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tintaSuave)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .cartao()
            } else {
                ForEach(loja.produtos, id: \.id) { produto in
                    cartaoDoPlano(produto)
                        .transition(.cartao)
                }
            }

            if let erro = loja.erro {
                Label(erro, systemImage: "exclamationmark.circle")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.negativo)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.deslizarDeCima)
            }

            BotaoLume(
                titulo: loja.aComprar ? String(localized: "A comprar…") : textoDoBotao,
                simbolo: loja.aComprar ? nil : "sparkles"
            ) {
                guard let produto else { return }
                Task {
                    if await loja.comprar(produto) { dismiss() }
                }
            }
            .disabled(produto == nil || loja.aComprar)
            .padding(.top, 4)
        }
    }

    private var textoDoBotao: String {
        guard let produto else { return String(localized: "Assinar") }
        if loja.elegivelParaOferta, let oferta = produto.subscription?.introductoryOffer, oferta.paymentMode == .freeTrial {
            return String(localized: "Experimentar \(Self.periodo(oferta.period)) grátis")
        }
        return String(localized: "Assinar por \(produto.displayPrice)")
    }

    private func cartaoDoPlano(_ produto: Product) -> some View {
        let selecionado = produto.id == escolhido
        let anual = produto.id == LumePlus.anual
        let poupanca: Int? = anual ? loja.mensal.flatMap { LumePlus.poupancaDoAnual(mensal: $0.price, anual: produto.price) } : nil
        return Button {
            withAnimation(Tema.Movimento.rapido) { escolhido = produto.id }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().strokeBorder(selecionado ? Tema.castanho : Tema.tintaSuave.opacity(0.45), lineWidth: 1.5)
                    if selecionado {
                        Circle().fill(Tema.castanho).frame(width: 10, height: 10)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(anual ? String(localized: "Anual") : String(localized: "Mensal"))
                            .font(Tema.fonte(16, .semibold))
                            .foregroundStyle(Tema.tinta)
                        if let poupanca {
                            Text("Poupas \(poupanca)%")
                                .font(Tema.fonte(11, .semibold))
                                .foregroundStyle(Tema.castanho)
                                .padding(.horizontal, 8)
                                .frame(height: 22)
                                .background(Tema.cafe, in: Capsule())
                        }
                    }
                    if loja.elegivelParaOferta, let oferta = produto.subscription?.introductoryOffer, oferta.paymentMode == .freeTrial {
                        // O preço depois da oferta é do período do plano (antes dizia
                        // sempre "/ano", também no mensal).
                        Text(anual
                            ? String(localized: "\(Self.periodo(oferta.period)) grátis, depois \(produto.displayPrice)/ano")
                            : String(localized: "\(Self.periodo(oferta.period)) grátis, depois \(produto.displayPrice)/mês"))
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                    } else {
                        Text(anual ? String(localized: "Pagas uma vez por ano") : String(localized: "Cancelas quando quiseres"))
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(produto.displayPrice)
                        .font(Tema.fonte(17, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                    Text(anual ? String(localized: "por ano") : String(localized: "por mês"))
                        .font(Tema.fonte(11))
                        .foregroundStyle(Tema.tintaSuave)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao(selecionado ? Tema.cafe : Tema.superficie)
            .overlay {
                RoundedRectangle(cornerRadius: Tema.Raio.cartao)
                    .strokeBorder(selecionado ? Tema.castanho.opacity(0.55) : .clear, lineWidth: 1.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
        }
        .buttonStyle(EscalaAoTocar())
        .sensoryFeedback(.selection, trigger: selecionado)
        .accessibilityAddTraits(selecionado ? [.isSelected] : [])
    }

    private var rodape: some View {
        VStack(spacing: 10) {
            HStack(spacing: 18) {
                Button("Restaurar compras") { Task { await loja.restaurar() } }
                    .frame(minHeight: 44)
                // A App Store pede os termos e a privacidade junto à compra.
                Button("Termos") { openURL(LigacoesDaLume.termos) }
                    .frame(minHeight: 44)
                Button("Privacidade") { openURL(LigacoesDaLume.privacidade) }
                    .frame(minHeight: 44)
            }
            .font(Tema.fonte(13, .semibold))
            .foregroundStyle(Tema.castanho)
            // Texto exigido pela App Store junto à compra: fica à vista.
            NotaDeRodape("A assinatura renova sozinha até a cancelares, pelo menos 24 horas antes do fim do período, em Definições → Apple ID → Assinaturas. O pagamento é feito pela tua conta Apple.", simbolo: "arrow.clockwise")
        }
        .frame(maxWidth: .infinity)
    }

    private var jaTens: some View {
        VStack(spacing: 14) {
            Label("O teu Lume Plus está ativo.", systemImage: "checkmark.seal.fill")
                .font(Tema.fonte(15, .semibold))
                .foregroundStyle(Tema.castanho)
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(Tema.cafe, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
                .symbolEffect(.bounce, value: loja.temPlus)
            BotaoLume(titulo: "Gerir assinatura", simbolo: "gearshape", estilo: .secundario) { gerir = true }
        }
    }

    /// "1 semana", "1 mês"…
    static func periodo(_ periodo: Product.SubscriptionPeriod) -> String {
        let n = periodo.value
        return switch periodo.unit {
        case .day: n == 7 ? String(localized: "1 semana") : n == 1 ? String(localized: "1 dia") : String(localized: "\(n) dias")
        case .week: n == 1 ? String(localized: "1 semana") : String(localized: "\(n) semanas")
        case .month: n == 1 ? String(localized: "1 mês") : String(localized: "\(n) meses")
        case .year: n == 1 ? String(localized: "1 ano") : String(localized: "\(n) anos")
        @unknown default: "\(n)"
        }
    }
}

/// O lugar de uma funcionalidade do Plus quando ainda não o tens: diz o
/// que é e abre a assinatura.
struct BloqueioPlus: View {
    let funcionalidade: LumePlus.Funcionalidade
    @State private var aAssinar = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                IconeDourado(simbolo: funcionalidade.simbolo, lado: 44)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Lume Plus")
                            .font(Tema.fonte(12, .semibold))
                    }
                    .foregroundStyle(Tema.castanho)
                    Text(funcionalidade.titulo)
                        .font(Tema.fonte(17, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text(funcionalidade.descricao)
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            BotaoLume(titulo: "Desbloquear com o Plus", simbolo: "sparkles", fundoPersonalizado: Tema.superficie) {
                aAssinar = true
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
        .sheet(isPresented: $aAssinar) { AssinaturaView() }
    }
}

extension View {
    /// Mostra este conteúdo a quem tem o Plus; aos outros, o convite.
    func exigePlus(_ funcionalidade: LumePlus.Funcionalidade) -> some View {
        modifier(ExigePlus(funcionalidade: funcionalidade))
    }
}

private struct ExigePlus: ViewModifier {
    let funcionalidade: LumePlus.Funcionalidade
    @State private var loja = LojaDaLume.partilhada

    func body(content: Content) -> some View {
        if loja.pode(funcionalidade) {
            content
        } else {
            BloqueioPlus(funcionalidade: funcionalidade)
        }
    }
}

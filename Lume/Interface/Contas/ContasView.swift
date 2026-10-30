import SwiftData
import SwiftUI

/// As contas como cartões: desliza para escolher (o próximo cartão
/// espreita à direita e os pontos dizem quantas há), vê o saldo e o resumo
/// do mês de cada uma. A gestão vive nas Definições.
///
/// Abre-se dentro do `NavigationStack` do Perfil: não tem pilha própria,
/// esconde a barra do sistema e mostra o voltar do cabeçalho padrão.
struct ContasView: View {
    @Environment(\.dismiss) private var dismiss
    /// Verdadeiro quando foi empurrado (Perfil); na raiz não há voltar.
    @Environment(\.isPresented) private var foiAberto
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @Query(sort: \Transacao.data, order: .reverse) private var transacoes: [Transacao]

    @State private var contaSelecionada: PersistentIdentifier?
    @State private var contaDosMovimentos: Conta?
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    private var ordenadas: [Conta] { contas.ordenadasPorPrincipal }

    private var contaAtual: Conta? {
        contas.first { $0.persistentModelID == contaSelecionada } ?? ordenadas.first
    }

    private var legenda: String {
        contas.count == 1 ? String(localized: "1 conta") : String(localized: "\(contas.count) contas")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(
                    legenda: legenda,
                    titulo: "Contas",
                    aoVoltar: foiAberto ? { dismiss() } : nil
                ) {
                    BotaoDeExplicacao(titulo: "Contas", pontos: [
                        PontoDeExplicacao("hand.draw", "Mudar de conta", "Desliza os cartões. Os pontos dizem quantas contas tens."),
                        PontoDeExplicacao("gearshape", "Gerir contas", "Cria, edita e elimina contas no Perfil, em Contas e carteiras."),
                    ])
                }
                .padding(.horizontal, Tema.margemDoEcra)

                if contas.isEmpty {
                    EstadoVazio(
                        ilustracao: .cartoes,
                        titulo: String(localized: "Sem contas"),
                        texto: String(localized: "Cria-as no Perfil, em Contas e carteiras.")
                    )
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.top, 40)
                    .entrada(0)
                } else {
                    CarrosselDeCartoes(contas: ordenadas, selecionada: $contaSelecionada)
                        .entrada(0)

                    if let conta = contaAtual {
                        VStack(alignment: .leading, spacing: 16) {
                            if conta.saldoAtual < .zero {
                                avisoDeDescoberto(conta)
                                    .transition(.deslizarDeCima)
                            }
                            resumo(de: conta)
                        }
                        .padding(.horizontal, Tema.margemDoEcra)
                        // Ao deslizar para outra conta, os números rodam no
                        // sítio em vez de saltarem.
                        .animation(Tema.Movimento.ou(Tema.Movimento.suave, reduzir: reduzirMovimento), value: conta.persistentModelID)
                        .entrada(1)
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $contaDosMovimentos) { conta in
            MovimentosDaContaView(conta: conta)
        }
    }

    // MARK: - Descoberto

    /// Um descoberto é informação crítica, mas dita com calma: vermelho
    /// suave, sem alarmes.
    private func avisoDeDescoberto(_ conta: Conta) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tema.negativo)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text("Conta a descoberto")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.negativo)
                Text("Uma receita ou transferência repõe o saldo.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tinta)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Tema.fundoNegativo, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Resumo do mês da conta

    /// O que este ecrã acrescenta ao Movimentos: a visão por conta.
    /// O extrato da conta abre-se na última linha do cartão.
    private func resumo(de conta: Conta) -> some View {
        let resumo = resumoDoMes(de: conta)
        return VStack(alignment: .leading, spacing: 0) {
            Legenda(String(localized: "Este mês · \(conta.nome)"))
                .contentTransition(.opacity)
                .padding(.top, 20)
                .padding(.bottom, 4)

            linhaDeResumo(String(localized: "Saldo atual"), FormatadorDeMoeda.texto(conta.saldoAtual),
                          cor: conta.saldoAtual < .zero ? Tema.negativo : Tema.tinta)
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Recebido"),
                          resumo.recebido > .zero ? "+\(FormatadorDeMoeda.texto(resumo.recebido))" : FormatadorDeMoeda.texto(.zero),
                          cor: resumo.recebido > .zero ? Tema.positivo : Tema.tinta)
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Gasto"), resumo.gasto > .zero ? "−\(FormatadorDeMoeda.texto(resumo.gasto))" : FormatadorDeMoeda.texto(.zero), cor: Tema.tinta)
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Movimentos"), "\(resumo.quantos)", cor: Tema.tinta)
            Divider().overlay(Tema.separador)

            Button {
                contaDosMovimentos = conta
            } label: {
                HStack {
                    Text("Ver movimentos desta conta")
                        .font(Tema.fonte(15, .medium))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(Tema.ouro)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(EscalaAoTocar())
            .padding(.bottom, 2)
        }
        .padding(.horizontal, 20)
        .cartao()
    }

    private func linhaDeResumo(_ titulo: String, _ valor: String, cor: Color) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
            Spacer()
            Text(valor)
                .font(Tema.fonte(15, .medium))
                .monospacedDigit()
                .foregroundStyle(cor)
                .contentTransition(.numericText())
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    private func resumoDoMes(de conta: Conta) -> (gasto: Decimal, recebido: Decimal, quantos: Int) {
        let calendario = Calendar.current
        let doMes = transacoes.filter { transacao in
            transacao.conta?.persistentModelID == conta.persistentModelID
                && calendario.isDate(transacao.data, equalTo: .now, toGranularity: .month)
        }
        let gasto = doMes.filter { $0.tipo == .despesa }.reduce(Decimal.zero) { $0 + $1.valor }
        let recebido = doMes.filter { $0.tipo == .receita }.reduce(Decimal.zero) { $0 + $1.valor }
        return (gasto, recebido, doMes.count)
    }
}

// MARK: - Movimentos de uma conta

/// O extrato de uma só conta, agrupado por dia, com o cabeçalho padrão.
private struct MovimentosDaContaView: View {
    let conta: Conta
    @Environment(\.dismiss) private var dismiss

    private var movimentos: [Transacao] {
        (conta.transacoes ?? []).sorted { $0.data > $1.data }
    }

    private var porDia: [(dia: Date, transacoes: [Transacao])] {
        let calendario = Calendar.current
        return Dictionary(grouping: movimentos) { calendario.startOfDay(for: $0.data) }
            .sorted { $0.key > $1.key }
            .map { (dia: $0.key, transacoes: $0.value.sorted { $0.data > $1.data }) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(
                    legenda: movimentos.count == 1 ? String(localized: "1 movimento") : String(localized: "\(movimentos.count) movimentos"),
                    titulo: conta.nome,
                    aoVoltar: { dismiss() }
                )

                if movimentos.isEmpty {
                    EstadoVazio(
                        ilustracao: .carteira,
                        titulo: String(localized: "Sem movimentos"),
                        texto: String(localized: "Os registos feitos nesta conta aparecem aqui.")
                    )
                    .padding(.top, 40)
                } else {
                    ForEach(porDia, id: \.dia) { grupo in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(titulo(para: grupo.dia))
                                    .font(Tema.fonte(15, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                Spacer()
                                Text(saldoDoDia(grupo.transacoes))
                                    .font(Tema.fonte(12, .medium))
                                    .monospacedDigit()
                                    .textoDourado()
                            }

                            VStack(spacing: 0) {
                                ForEach(Array(grupo.transacoes.enumerated()), id: \.element.persistentModelID) { indice, transacao in
                                    if indice > 0 {
                                        Divider().overlay(Tema.separador)
                                    }
                                    LinhaDeTransacao(transacao: transacao, estilo: .extrato)
                                }
                            }
                            .padding(.horizontal, 16)
                            .cartao()
                        }
                    }
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// "Hoje, 1 outubro" · "Ontem, 30 setembro" · "Segunda-feira, 28 setembro".
    private func titulo(para dia: Date) -> String {
        let calendario = Calendar.current
        let local = FormatadorDeMoeda.localidade
        let diaEMes = "\(dia.formatted(.dateTime.day().locale(local))) \(dia.formatted(.dateTime.month(.wide).locale(local)))"
        if calendario.isDateInToday(dia) { return String(localized: "Hoje, \(diaEMes)") }
        if calendario.isDateInYesterday(dia) { return String(localized: "Ontem, \(diaEMes)") }
        let semana = dia.formatted(.dateTime.weekday(.wide).locale(local))
        return "\(semana.prefix(1).uppercased() + semana.dropFirst()), \(diaEMes)"
    }

    /// O total do dia, só com os movimentos desse dia: "+12,00 €" ou "−106,90 €".
    private func saldoDoDia(_ transacoes: [Transacao]) -> String {
        let total = transacoes.reduce(Decimal.zero) { soma, transacao in
            transacao.tipo == .receita ? soma + transacao.valor : soma - transacao.valor
        }
        let texto = FormatadorDeMoeda.texto(total)
        return total > .zero ? "+\(texto)" : texto
    }
}

// MARK: - Carrossel

/// Carrossel reutilizável dos cartões (Perfil → Contas e carteiras).
struct CarrosselDeContas: View {
    /// Com isto, tocar num cartão (ou em "Mudar o design") abre a escolha
    /// do desenho dessa conta.
    var aoEditar: ((Conta) -> Void)?

    @Query(sort: \Conta.nome) private var contas: [Conta]
    @State private var selecionada: PersistentIdentifier?

    var body: some View {
        CarrosselDeCartoes(contas: contas.ordenadasPorPrincipal, selecionada: $selecionada, aoEditar: aoEditar)
    }
}

/// Um cartão por paragem, com o seguinte a espreitar à direita e pontos
/// de página por baixo — percebe-se logo que há mais para deslizar.
/// Sem inclinações nem efeitos ao deslizar: só o movimento do dedo.
private struct CarrosselDeCartoes: View {
    let contas: [Conta]
    @Binding var selecionada: PersistentIdentifier?
    var aoEditar: ((Conta) -> Void)?

    /// Quanto do próximo cartão fica à vista.
    private let espreitadela: CGFloat = 28

    private var atual: PersistentIdentifier? {
        selecionada ?? contas.first?.persistentModelID
    }

    var body: some View {
        VStack(spacing: 4) {
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(contas) { conta in
                        CartaoDeConta(conta: conta)
                            .contentShape(Rectangle())
                            .onTapGesture { aoEditar?(conta) }
                            .accessibilityAction(named: Text("Mudar o design")) { aoEditar?(conta) }
                            .containerRelativeFrame(.horizontal) { largura, _ in
                                contas.count > 1 ? max(largura - espreitadela, 0) : largura
                            }
                            .id(conta.persistentModelID)
                    }
                }
                .padding(.vertical, 10)
                .scrollTargetLayout()
            }
            // A sombra dos cartões não fica cortada nas margens da ScrollView.
            .scrollClipDisabled()
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $selecionada)
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, Tema.margemDoEcra, for: .scrollContent)

            if contas.count > 1 {
                pontos
            }
            if let aoEditar, let conta = contas.first(where: { $0.persistentModelID == atual }) {
                Button { aoEditar(conta) } label: {
                    Label("Mudar o design", systemImage: "paintbrush")
                        .font(Tema.fonte(14, .semibold))
                        .foregroundStyle(Tema.ouro)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 40)
                        .background(Tema.cafe, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(EscalaAoTocar())
                .padding(.top, 6)
            }
        }
        // Um toque leve a cada cartão que assenta.
        .sensoryFeedback(.selection, trigger: selecionada)
    }

    private var pontos: some View {
        HStack(spacing: 6) {
            ForEach(contas) { conta in
                let ativa = conta.persistentModelID == atual
                Button {
                    withAnimation(Tema.Movimento.mola) {
                        selecionada = conta.persistentModelID
                    }
                } label: {
                    // O ponto ativo alonga-se em cápsula — vê-se melhor onde se está.
                    Capsule()
                        .fill(ativa ? Tema.ouro : AnyShapeStyle(Tema.separador))
                        .frame(width: ativa ? 16 : 7, height: 7)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(Tema.Movimento.rapido, value: atual)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rotuloDosPontos)
        // Com o VoiceOver: deslizar para cima/baixo muda de conta.
        .accessibilityAdjustableAction { direcao in
            let posicao = contas.firstIndex { $0.persistentModelID == atual } ?? 0
            let nova = direcao == .increment ? posicao + 1 : posicao - 1
            guard contas.indices.contains(nova) else { return }
            withAnimation(Tema.Movimento.mola) { selecionada = contas[nova].persistentModelID }
        }
    }

    private var rotuloDosPontos: String {
        let posicao = (contas.firstIndex { $0.persistentModelID == atual } ?? 0) + 1
        return String(localized: "Conta \(posicao) de \(contas.count)")
    }
}

// MARK: - Cartão

/// O cartão de uma conta: o desenho metálico escolhido e, por baixo, o
/// nome, o tipo e o saldo. Os dados ficam fora do metal para não
/// chocarem com o chip e o "LUME" de cada desenho.
struct CartaoDeConta: View {
    let conta: Conta

    private var descoberto: Bool { conta.saldoAtual < .zero }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ImagemDoCartao(desenho: conta.desenho)

            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(conta.nome)
                            .font(Tema.fonte(16, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .lineLimit(1)
                        if conta.principal {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(Tema.dourado)
                        }
                    }
                    Text(conta.tipo.nome)
                        .font(Tema.fonte(12, .medium))
                        .foregroundStyle(Tema.tintaSuave)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    saldo
                    if descoberto {
                        Text("A descoberto")
                            .font(Tema.fonte(11, .semibold))
                            .foregroundStyle(Tema.negativo)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rotulo)
    }

    /// Euros grandes e cêntimos menores, com o sinal "−" tipográfico.
    private var saldo: some View {
        let texto = FormatadorDeMoeda.texto(conta.saldoAtual)
        let virgula = texto.lastIndex(of: ",") ?? texto.endIndex
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(texto[..<virgula])
                .font(Tema.fonte(22, .semibold))
            Text(texto[virgula...])
                .font(Tema.fonte(13, .medium))
                .opacity(0.8)
        }
        .foregroundStyle(descoberto ? Tema.negativo : Tema.tinta)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var rotulo: String {
        var partes = [conta.nome, conta.tipo.nome, String(localized: "cartão \(conta.desenho.nome)")]
        if conta.principal { partes.append(String(localized: "conta principal")) }
        partes.append(String(localized: "saldo \(FormatadorDeMoeda.falado(conta.saldoAtual))"))
        if descoberto { partes.append(String(localized: "a descoberto")) }
        return partes.joined(separator: ", ")
    }
}

/// Só o metal: a imagem do desenho na proporção de um cartão a sério.
struct ImagemDoCartao: View {
    let desenho: DesenhoDoCartao

    var body: some View {
        Image(desenho.imagem)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: .infinity)
            .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
            .accessibilityHidden(true)
    }
}

/// A escolha do desenho: o cartão escolhido em grande e, por baixo, os
/// dez em miniatura para tocar.
struct EscolhaDeDesenho: View {
    @Binding var desenho: DesenhoDoCartao
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    var body: some View {
        VStack(spacing: 14) {
            ImagemDoCartao(desenho: desenho)
                .id(desenho)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .scale(scale: 0.96)),
                    removal: .opacity
                ))
                .padding(.horizontal, 12)

            Text(desenho.nome)
                .font(Tema.fonte(14, .medium))
                .foregroundStyle(Tema.tintaSuave)
                .contentTransition(.opacity)

            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(DesenhoDoCartao.allCases) { opcao in
                        let escolhido = opcao == desenho
                        Button {
                            withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) { desenho = opcao }
                        } label: {
                            Image(opcao.imagem)
                                .resizable()
                                .interpolation(.high)
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 72)
                                .padding(4)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9)
                                        .strokeBorder(escolhido ? Tema.dourado : .clear, lineWidth: 2)
                                )
                                .scaleEffect(escolhido ? 1 : 0.94)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(EscalaAoTocar())
                        .accessibilityLabel(opcao.nome)
                        .accessibilityAddTraits(escolhido ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
        .sensoryFeedback(.selection, trigger: desenho)
    }
}

private extension Array where Element == Conta {
    /// A principal vem sempre à frente do carrossel.
    var ordenadasPorPrincipal: [Conta] {
        sorted { ($0.principal ? 0 : 1, $0.nome) < ($1.principal ? 0 : 1, $1.nome) }
    }
}

#Preview {
    NavigationStack {
        ContasView()
    }
    .modelContainer(ContentorDeDados.emMemoria())
}

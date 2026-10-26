import SwiftData
import SwiftUI

/// O questionário do Descobrir: uma pergunta por ecrã, adaptativo, com
/// "Não sei" sempre que a pergunta o permite. Cada resposta fica guardada
/// logo no perfil — sair a meio não perde nada.
struct QuestionarioView: View {
    let pacote: PacoteDePais
    /// Para rever um bloco: começa na primeira pergunta dele.
    var blocoInicial: String?

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    @State private var respostas = Respostas()
    @State private var atual: String?
    /// A rever um bloco: ao chegar ao fim dele, volta ao resumo.
    @State private var aRever: String?
    @State private var carregado = false

    private var visiveis: [Pergunta] { Questionario.visiveis(pacote, respostas) }
    private var pergunta: Pergunta? { atual.flatMap { id in visiveis.first { $0.id == id } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            barraDeCima
            if let pergunta {
                EcraDePergunta(pergunta: pergunta, resposta: respostas[pergunta.id]) { valor in
                    responder(pergunta, valor)
                }
                .id(pergunta.id)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .opacity))
            } else {
                feito
            }
        }
        .background(Tema.fundo)
        .animation(.snappy, value: atual)
        .onAppear(perform: carregar)
    }

    private func carregar() {
        guard !carregado else { return }
        carregado = true
        respostas = PerfilFinanceiro.atual(em: contexto).respostas
        if let blocoInicial {
            aRever = blocoInicial
            atual = visiveis.first { $0.bloco == blocoInicial }?.id
        } else {
            atual = Questionario.seguinte(pacote, respostas)?.id
        }
    }

    private func responder(_ pergunta: Pergunta, _ valor: ValorDeResposta) {
        respostas[pergunta.id] = valor
        let perfil = PerfilFinanceiro.atual(em: contexto)
        perfil.respostas = respostas
        try? contexto.save()

        if let aRever {
            // Rever um bloco: a pergunta seguinte do mesmo bloco, ou o fim.
            let doBloco = visiveis.filter { $0.bloco == aRever }
            let indice = doBloco.firstIndex { $0.id == pergunta.id }
            atual = indice.flatMap { doBloco.indices.contains($0 + 1) ? doBloco[$0 + 1].id : nil }
            if atual == nil { self.aRever = nil }
        } else {
            atual = Questionario.seguinte(pacote, respostas)?.id
        }
    }

    private func voltar() {
        guard let atual, let indice = visiveis.firstIndex(where: { $0.id == atual }), indice > 0 else {
            dismiss()
            return
        }
        self.atual = visiveis[indice - 1].id
    }

    // MARK: - Barra de cima

    private var barraDeCima: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                BotaoRedondo(simbolo: pergunta == nil ? "xmark" : "chevron.left", rotulo: pergunta == nil ? String(localized: "Fechar") : String(localized: "Voltar")) {
                    pergunta == nil ? dismiss() : voltar()
                }
                Spacer()
                if pergunta != nil {
                    Button("Sair") { dismiss() }
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.castanho)
                }
            }
            if let pergunta {
                let bloco = Questionario.blocos(pacote, respostas).first { $0.bloco == pergunta.bloco }
                let indice = visiveis.filter { $0.bloco == pergunta.bloco }.firstIndex { $0.id == pergunta.id } ?? 0
                HStack(alignment: .firstTextBaseline) {
                    Legenda(pergunta.bloco)
                    Spacer()
                    Text("\(indice + 1) de \(bloco?.total ?? 1)")
                        .font(Tema.fonte(12, .medium))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tintaSuave)
                        .contentTransition(.numericText())
                }
                .padding(.top, 8)
                // A barra mostra o questionário todo; o bloco vai por cima.
                BarraDeProgresso(fracao: Questionario.progresso(pacote, respostas), altura: 6)
            }
        }
        .padding(.horizontal, Tema.margemDoEcra)
        .padding(.top, 12)
    }

    // MARK: - Feito

    private var feito: some View {
        let resultado = MotorDeDireitos.avaliar(pacote, respostas: respostas, hoje: .now, calendario: .current)
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            Legenda("Feito")
                            if resultado.valorEstimadoMaximo > 0 {
                                Text("Podes ter direito a até")
                                    .font(Tema.fonte(14))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .padding(.top, 6)
                                ValorEmEuros(valor: resultado.valorEstimadoMaximo, tamanho: 40, emEuros: true)
                                Text("por ano")
                                    .font(Tema.fonte(12))
                                    .foregroundStyle(Tema.tintaSuave)
                            } else {
                                Text("Respostas guardadas")
                                    .font(Tema.fonte(24, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                    .padding(.top, 6)
                            }
                        }
                        Spacer(minLength: 0)
                        Ilustracao(tipo: .frasco, escala: 0.56)
                            .padding(.trailing, -12)
                    }
                    Text("Estimativa a partir das tuas respostas. Ficam só no teu iPhone.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        contador("Tens direito", resultado.temDireito.count, simbolo: "checkmark.seal.fill")
                        contador("Quase", resultado.quase.count, simbolo: "circle.lefthalf.filled")
                        contador("Talvez", resultado.talvez.count, simbolo: "questionmark.circle.fill")
                    }
                }
                .padding(22)
                .cartaoCafe()
                .padding(.top, 16)

                BotaoLume(titulo: "Ver os apoios", simbolo: "arrow.right") { dismiss() }

                VStack(alignment: .leading, spacing: 12) {
                    TituloDeSeccao(titulo: "Rever respostas")
                    VStack(spacing: 0) {
                        let blocos = Questionario.blocos(pacote, respostas)
                        ForEach(Array(blocos.enumerated()), id: \.element.bloco) { indice, bloco in
                            if indice > 0 { Divisoria() }
                            Button {
                                aRever = bloco.bloco
                                atual = visiveis.first { $0.bloco == bloco.bloco }?.id
                            } label: {
                                HStack(spacing: 12) {
                                    Text(bloco.bloco)
                                        .font(Tema.fonte(15, .medium))
                                        .foregroundStyle(Tema.tinta)
                                    Spacer()
                                    if bloco.respondidas >= bloco.total {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 15))
                                            .foregroundStyle(Tema.castanho)
                                    } else {
                                        Text("\(bloco.respondidas) de \(bloco.total)")
                                            .font(Tema.fonte(13))
                                            .monospacedDigit()
                                            .foregroundStyle(Tema.tintaSuave)
                                    }
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Tema.tintaFosca)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(ToqueDeCartao())
                        }
                    }
                    .padding(.vertical, 4)
                    .cartao()
                }
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.bottom, 24)
        }
    }

    private func contador(_ titulo: LocalizedStringKey, _ valor: Int, simbolo: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: simbolo)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tema.castanho)
            Text("\(valor)")
                .font(Tema.fonte(22, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
            Text(titulo)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.superficie.opacity(0.75), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Uma pergunta e a forma de lhe responder, conforme o tipo.
private struct EcraDePergunta: View {
    let pergunta: Pergunta
    let resposta: ValorDeResposta?
    let aoResponder: (ValorDeResposta) -> Void

    @State private var numero = ""
    @State private var data = Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    @State private var escolhidas: Set<String> = []
    /// A opção tocada fica marcada um instante antes de passar à seguinte.
    @State private var tocada: String?
    @FocusState private var focado: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(pergunta.texto)
                        .font(Tema.fonte(28, .semibold))
                        .tracking(-0.3)
                        .foregroundStyle(Tema.tinta)
                        .fixedSize(horizontal: false, vertical: true)
                    if let ajuda = pergunta.ajuda {
                        Text(ajuda)
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tintaSuave)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 28)

                resposta(para: pergunta.tipo)

                if pergunta.permiteNaoSei {
                    Button { escolher("naoSei", .naoSei) } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "questionmark.circle")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Não sei")
                                .font(Tema.fonte(14, .semibold))
                        }
                        .foregroundStyle(Tema.castanho)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(Tema.bege, in: Capsule())
                    }
                    .buttonStyle(ToqueDeCartao())
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear(perform: preencher)
    }

    /// Ao rever, a resposta anterior já vem escolhida.
    private func preencher() {
        switch resposta {
        case .numero(let valor): numero = valor.formatted(.number.locale(FormatadorDeMoeda.localidade).grouping(.never))
        case .data(let valor): data = valor
        case .opcoes(let ids): escolhidas = Set(ids)
        default: break
        }
        if pergunta.tipo == .numero { focado = true }
    }

    @ViewBuilder
    private func resposta(para tipo: TipoDePergunta) -> some View {
        switch tipo {
        case .escolha:
            VStack(spacing: 10) {
                ForEach(pergunta.opcoes) { opcao in
                    opcaoBotao(opcao.texto, selecionada: marcada(opcao.id, resposta == .texto(opcao.id))) {
                        escolher(opcao.id, .texto(opcao.id))
                    }
                }
            }
        case .simNao:
            HStack(spacing: 10) {
                opcaoBotao(String(localized: "Sim"), simbolo: "checkmark", selecionada: marcada("sim", resposta == .booleano(true))) {
                    escolher("sim", .booleano(true))
                }
                opcaoBotao(String(localized: "Não"), simbolo: "xmark", selecionada: marcada("nao", resposta == .booleano(false))) {
                    escolher("nao", .booleano(false))
                }
            }
        case .multipla:
            VStack(spacing: 10) {
                ForEach(pergunta.opcoes) { opcao in
                    opcaoBotao(opcao.texto, selecionada: escolhidas.contains(opcao.id), marcavel: true) {
                        if escolhidas.contains(opcao.id) { escolhidas.remove(opcao.id) } else { escolhidas.insert(opcao.id) }
                    }
                }
                BotaoLume(titulo: escolhidas.isEmpty ? String(localized: "Nenhuma destas") : String(localized: "Seguinte")) {
                    aoResponder(.opcoes(pergunta.opcoes.map(\.id).filter(escolhidas.contains)))
                }
                .padding(.top, 6)
            }
        case .numero:
            VStack(spacing: 14) {
                TextField("0", text: $numero)
                    .keyboardType(.decimalPad)
                    .focused($focado)
                    .font(Tema.fonte(36, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tinta)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .cartao(raio: 20)
                    .overlay {
                        RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(focado ? Tema.castanho.opacity(0.45) : .clear, lineWidth: 1.5)
                    }
                    .animation(.snappy(duration: 0.2), value: focado)
                BotaoLume(titulo: "Seguinte") {
                    if let valor = Self.decimal(numero) { aoResponder(.numero(valor)) }
                }
                .disabled(Self.decimal(numero) == nil)
            }
        case .data:
            VStack(spacing: 14) {
                DatePicker("", selection: $data, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .environment(\.locale, FormatadorDeMoeda.localidade)
                    .frame(maxWidth: .infinity)
                    .cartao()
                BotaoLume(titulo: "Seguinte") { aoResponder(.data(DataDoPacote.diaCivil(data, calendario: .current))) }
            }
        }
    }

    /// "1 200,50" ou "1200.5" — vírgula ou ponto, com ou sem espaços.
    static func decimal(_ texto: String) -> Decimal? {
        let limpo = texto.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !limpo.isEmpty else { return nil }
        return Decimal(string: limpo, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Ao tocar, a opção fica marcada antes de a resposta avançar.
    private func marcada(_ id: String, _ jaRespondida: Bool) -> Bool {
        tocada.map { $0 == id } ?? jaRespondida
    }

    private func escolher(_ id: String, _ valor: ValorDeResposta) {
        guard tocada == nil else { return }
        withAnimation(.snappy(duration: 0.18)) { tocada = id }
        Task {
            try? await Task.sleep(for: .milliseconds(240))
            aoResponder(valor)
        }
    }

    private func opcaoBotao(_ texto: String, simbolo: String? = nil, selecionada: Bool, marcavel: Bool = false, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            HStack(spacing: 14) {
                if let simbolo {
                    Image(systemName: simbolo)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(selecionada ? Tema.castanho : Tema.tintaSuave)
                } else {
                    Marca(selecionada: selecionada, quadrada: marcavel)
                }
                Text(texto)
                    .font(Tema.fonte(16, selecionada ? .semibold : .regular))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .cartao(selecionada ? Tema.cafe : Tema.superficie, raio: 18)
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(selecionada ? Tema.castanho.opacity(0.55) : .clear, lineWidth: 1.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(ToqueDeCartao())
        .animation(.snappy(duration: 0.18), value: selecionada)
        .sensoryFeedback(.selection, trigger: selecionada)
        .accessibilityAddTraits(selecionada ? [.isSelected] : [])
    }
}

/// O círculo (ou quadrado, nas escolhas múltiplas) à esquerda de cada opção.
private struct Marca: View {
    let selecionada: Bool
    var quadrada = false

    var body: some View {
        let forma = RoundedRectangle(cornerRadius: quadrada ? 6 : 11, style: .continuous)
        ZStack {
            forma.strokeBorder(selecionada ? Tema.castanho : Tema.tintaSuave.opacity(0.45), lineWidth: 1.5)
            if selecionada {
                if quadrada {
                    forma.fill(Tema.castanho)
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Tema.superficie)
                } else {
                    Circle()
                        .fill(Tema.castanho)
                        .frame(width: 10, height: 10)
                }
            }
        }
        .frame(width: 22, height: 22)
        .transition(.scale)
    }
}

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
                BotaoRedondo(simbolo: pergunta == nil ? "xmark" : "chevron.left", rotulo: pergunta == nil ? "Fechar" : "Voltar") {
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
                HStack {
                    Legenda(pergunta.bloco)
                    Spacer()
                    Text("\(indice + 1) de \(bloco?.total ?? 1)")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
                // A barra mostra o questionário todo; o bloco vai por cima.
                BarraDeProgresso(fracao: Questionario.progresso(pacote, respostas))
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
                VStack(alignment: .leading, spacing: 8) {
                    Legenda("Feito")
                    Text(resultado.valorEstimadoMaximo > 0
                         ? "Até \(FormatadorDeMoeda.textoInteiroAgrupado(resultado.valorEstimadoMaximo)) € por ano"
                         : "Respostas guardadas")
                        .font(Tema.fonte(28, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("Estimativa a partir das tuas respostas. Ficam só no teu iPhone.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                }
                .padding(.top, 12)

                HStack(spacing: 10) {
                    contador("Tens direito", resultado.temDireito.count)
                    contador("Quase", resultado.quase.count)
                    contador("Talvez", resultado.talvez.count)
                }

                BotaoLume(titulo: "Ver os apoios", simbolo: "arrow.right") { dismiss() }

                VStack(alignment: .leading, spacing: 12) {
                    TituloDeSeccao(titulo: "Rever respostas")
                    VStack(spacing: 0) {
                        let blocos = Questionario.blocos(pacote, respostas)
                        ForEach(Array(blocos.enumerated()), id: \.element.bloco) { indice, bloco in
                            if indice > 0 {
                                Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 16)
                            }
                            Button {
                                aRever = bloco.bloco
                                atual = visiveis.first { $0.bloco == bloco.bloco }?.id
                            } label: {
                                HStack {
                                    Text(bloco.bloco)
                                        .font(Tema.fonte(15, .medium))
                                        .foregroundStyle(Tema.tinta)
                                    Spacer()
                                    Text("\(bloco.respondidas) de \(bloco.total)")
                                        .font(Tema.fonte(13))
                                        .foregroundStyle(Tema.tintaSuave)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Tema.tintaFosca)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(EscalaAoTocar())
                        }
                    }
                    .cartao()
                }
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.bottom, 24)
        }
    }

    private func contador(_ titulo: String, _ valor: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(valor)")
                .font(Tema.fonte(24, .semibold))
                .foregroundStyle(Tema.tinta)
            Text(titulo)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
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
    @FocusState private var focado: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(pergunta.texto)
                        .font(Tema.fonte(26, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .fixedSize(horizontal: false, vertical: true)
                    if let ajuda = pergunta.ajuda {
                        Text(ajuda)
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 20)

                resposta(para: pergunta.tipo)

                if pergunta.permiteNaoSei {
                    BotaoLume(titulo: "Não sei", estilo: .texto) { aoResponder(.naoSei) }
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
                    opcaoBotao(opcao.texto, selecionada: resposta == .texto(opcao.id)) { aoResponder(.texto(opcao.id)) }
                }
            }
        case .simNao:
            VStack(spacing: 10) {
                opcaoBotao("Sim", selecionada: resposta == .booleano(true)) { aoResponder(.booleano(true)) }
                opcaoBotao("Não", selecionada: resposta == .booleano(false)) { aoResponder(.booleano(false)) }
            }
        case .multipla:
            VStack(spacing: 10) {
                ForEach(pergunta.opcoes) { opcao in
                    opcaoBotao(opcao.texto, selecionada: escolhidas.contains(opcao.id), marcavel: true) {
                        if escolhidas.contains(opcao.id) { escolhidas.remove(opcao.id) } else { escolhidas.insert(opcao.id) }
                    }
                }
                BotaoLume(titulo: escolhidas.isEmpty ? "Nenhuma destas" : "Seguinte") {
                    aoResponder(.opcoes(pergunta.opcoes.map(\.id).filter(escolhidas.contains)))
                }
                .padding(.top, 6)
            }
        case .numero:
            VStack(spacing: 14) {
                TextField("0", text: $numero)
                    .keyboardType(.decimalPad)
                    .focused($focado)
                    .font(Tema.fonte(32, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .padding(18)
                    .cartao(raio: Tema.Raio.campo)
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

    private func opcaoBotao(_ texto: String, selecionada: Bool, marcavel: Bool = false, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            HStack(spacing: 12) {
                Text(texto)
                    .font(Tema.fonte(16, selecionada ? .semibold : .regular))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if marcavel || selecionada {
                    Image(systemName: selecionada ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18))
                        .foregroundStyle(selecionada ? Tema.ouro : AnyShapeStyle(Tema.tintaFosca))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao(raio: Tema.Raio.campo)
            .contentShape(Rectangle())
        }
        .buttonStyle(EscalaAoTocar())
        .sensoryFeedback(.selection, trigger: selecionada)
    }
}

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
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    @State private var respostas = Respostas()
    @State private var atual: String?
    /// A rever um bloco: ao chegar ao fim dele, volta ao resumo.
    @State private var aRever: String?
    @State private var carregado = false
    /// Para que lado vai a pergunta seguinte: a avançar entra pela direita,
    /// a voltar entra pela esquerda — o gesto bate certo com o sentido.
    @State private var aAvancar = true
    /// Sobe quando se chega ao fim, para o toque de sucesso.
    @State private var concluidos = 0

    private var visiveis: [Pergunta] { Questionario.visiveis(pacote, respostas) }
    private var pergunta: Pergunta? { atual.flatMap { id in visiveis.first { $0.id == id } } }

    /// A pergunta nova entra do lado para onde se vai; a antiga só
    /// desvanece (a direção dela ficaria desatualizada a meio da troca).
    private var transicaoDaPergunta: AnyTransition {
        guard !reduzirMovimento else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: aAvancar ? .trailing : .leading).combined(with: .opacity),
            removal: .opacity
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            barraDeCima
            if let pergunta {
                EcraDePergunta(pergunta: pergunta, resposta: respostas[pergunta.id]) { valor in
                    responder(pergunta, valor)
                }
                .id(pergunta.id)
                .transition(transicaoDaPergunta)
            } else {
                feito
                    .transition(.opacity)
            }
        }
        .background(Tema.fundo)
        .sensoryFeedback(.success, trigger: concluidos)
        .onAppear(perform: carregar)
    }

    /// Muda de pergunta com a curva da Lume (ou sem animação, se pedido).
    private func irPara(_ id: String?, avancar: Bool) {
        aAvancar = avancar
        withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) {
            atual = id
        }
        if id == nil && avancar { concluidos += 1 }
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
        #if DEBUG
        // Capturas de ecrã: `-pergunta <id>` mostra essa pergunta, e
        // `-respostas situacao=estudante,contaDeOutrem;irs=dependente`
        // finge as respostas anteriores (sem as guardar).
        let argumentos = CommandLine.arguments
        if let i = argumentos.firstIndex(of: "-respostas"), i + 1 < argumentos.count {
            for par in argumentos[i + 1].split(separator: ";") {
                let partes = par.split(separator: "=", maxSplits: 1).map(String.init)
                guard partes.count == 2, let pergunta = pacote.perguntas.first(where: { $0.id == partes[0] }) else { continue }
                let valores = partes[1].split(separator: ",").map(String.init)
                respostas[partes[0]] = switch pergunta.tipo {
                case .multipla: .opcoes(valores)
                case .simNao: .booleano(partes[1] == "sim")
                default: .texto(partes[1])
                }
            }
        }
        if let i = argumentos.firstIndex(of: "-pergunta"), i + 1 < argumentos.count {
            atual = argumentos[i + 1]
        }
        #endif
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
            let seguinte = indice.flatMap { doBloco.indices.contains($0 + 1) ? doBloco[$0 + 1].id : nil }
            if seguinte == nil { self.aRever = nil }
            irPara(seguinte, avancar: true)
        } else {
            irPara(Questionario.seguinte(pacote, respostas)?.id, avancar: true)
        }
    }

    /// Voltar leva à pergunta anterior. A rever um bloco, não sai dele: da
    /// primeira pergunta volta ao resumo, em vez de fechar o questionário.
    private func voltar() {
        guard let atual else { return dismiss() }
        let lista = aRever.map { bloco in visiveis.filter { $0.bloco == bloco } } ?? visiveis
        guard let indice = lista.firstIndex(where: { $0.id == atual }), indice > 0 else {
            if aRever != nil {
                aRever = nil
                irPara(nil, avancar: false)
            } else {
                dismiss()
            }
            return
        }
        irPara(lista[indice - 1].id, avancar: false)
    }

    /// Na primeira pergunta (fora de uma revisão), voltar fecha.
    private var voltarFecha: Bool {
        guard aRever == nil, let atual else { return true }
        return visiveis.first?.id == atual
    }

    // MARK: - Barra de cima

    /// Voltar/fechar à esquerda e "Sair" à direita, na mesma linha e à
    /// mesma distância do topo e do lado (como o `CabecalhoDeEcra`). Por
    /// baixo, o progresso: o nome do bloco, "3 de 5" nesse bloco e uma barra
    /// com um segmento por bloco — o que se conta e o que se vê batem certo.
    private var barraDeCima: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                let fecha = pergunta == nil || voltarFecha
                BotaoRedondo(simbolo: fecha ? "xmark" : "chevron.left", rotulo: fecha ? String(localized: "Fechar") : String(localized: "Voltar")) {
                    pergunta == nil ? dismiss() : voltar()
                }
                .contentTransition(.symbolEffect(.replace))
                Spacer()
                if pergunta != nil && !voltarFecha {
                    Button("Sair") { dismiss() }
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.castanho)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                        .accessibilityHint(String(localized: "As respostas já dadas ficam guardadas"))
                }
            }
            // Ecrã inteiro, sem margem à volta: o botão fica à distância do
            // topo também do lado.
            .padding(.horizontal, Tema.topoDaFolha)
            if let pergunta {
                let blocos = Questionario.blocos(pacote, respostas)
                let bloco = blocos.first { $0.bloco == pergunta.bloco }
                let indice = visiveis.filter { $0.bloco == pergunta.bloco }.firstIndex { $0.id == pergunta.id } ?? 0
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Legenda(pergunta.bloco)
                            .contentTransition(.opacity)
                        Spacer()
                        Text("Pergunta \(indice + 1) de \(bloco?.total ?? 1)")
                            .font(Tema.fonte(12, .medium))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                            .numeroAnimado(Double(indice))
                    }
                    BarraPorBlocos(blocos: blocos, atual: pergunta.bloco)
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "\(pergunta.bloco), pergunta \(indice + 1) de \(bloco?.total ?? 1)"))
                .accessibilityValue(String(localized: "\(Int((Questionario.progresso(pacote, respostas) * 100).rounded())) por cento do questionário respondido"))
            }
        }
        .padding(.top, Tema.topoDaFolha)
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
                                Text("por ano · estimativa")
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
                    HStack(spacing: 8) {
                        contador("Tens direito", resultado.temDireito.count, simbolo: "checkmark.seal.fill")
                        contador("Quase", resultado.quase.count, simbolo: "circle.lefthalf.filled")
                        contador("Talvez", resultado.talvez.count, simbolo: "questionmark.circle.fill")
                    }
                }
                .padding(22)
                .cartaoCafe()
                .padding(.top, 16)
                .entrada(0)

                BotaoLume(titulo: "Ver os apoios", simbolo: "arrow.right") { dismiss() }
                    .entrada(1)

                VStack(alignment: .leading, spacing: 12) {
                    TituloDeSeccao(titulo: "Rever respostas")
                    VStack(spacing: 0) {
                        let blocos = Questionario.blocos(pacote, respostas)
                        ForEach(Array(blocos.enumerated()), id: \.element.bloco) { indice, bloco in
                            if indice > 0 { Divisoria() }
                            Button {
                                aRever = bloco.bloco
                                irPara(visiveis.first { $0.bloco == bloco.bloco }?.id, avancar: true)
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
                                            .accessibilityLabel(String(localized: "Completo"))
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
                .entrada(2)
                VStack(alignment: .leading, spacing: 4) {
                    NotaDeRodape("As respostas ficam só no teu iPhone.", simbolo: "lock.fill")
                    AvisoInformativo()
                }
                .entrada(3)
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
        .background(Tema.superficie.opacity(0.75), in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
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
                        .padding(.horizontal, 18)
                        .frame(height: 44)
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
        // A "situação" era de escolha única: a resposta antiga vem marcada.
        case .texto(let id) where pergunta.tipo == .multipla: escolhidas = [id]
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
                    .animation(Tema.Movimento.rapido, value: focado)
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
        withAnimation(Tema.Movimento.rapido) { tocada = id }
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
        .animation(Tema.Movimento.rapido, value: selecionada)
        .sensoryFeedback(.selection, trigger: selecionada)
        .accessibilityAddTraits(selecionada ? [.isSelected] : [])
    }
}

/// O progresso do questionário em segmentos, um por bloco: cada um enche
/// com as respostas desse bloco e o bloco onde se está fica mais escuro.
private struct BarraPorBlocos: View {
    let blocos: [(bloco: String, total: Int, respondidas: Int)]
    let atual: String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(blocos, id: \.bloco) { bloco in
                let fracao = bloco.total > 0 ? Double(min(bloco.respondidas, bloco.total)) / Double(bloco.total) : 0
                GeometryReader { geometria in
                    ZStack(alignment: .leading) {
                        Capsule().fill(bloco.bloco == atual ? Tema.castanho.opacity(0.22) : Tema.bege)
                        Capsule()
                            .fill(Tema.douradoDaBarra)
                            .frame(width: geometria.size.width * fracao)
                    }
                }
                .frame(height: 5)
            }
        }
        .animation(Tema.Movimento.suave, value: blocos.map(\.respondidas))
        .accessibilityHidden(true)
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

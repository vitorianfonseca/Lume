import SwiftData
import SwiftUI

/// "Dividir à minha medida", em duas partes. **O teu perfil** (com quem
/// vives, casa, transporte, objetivos…) responde-se uma vez; nos meses
/// seguintes só se pergunta se mudou alguma coisa. **Este mês** muda todos
/// os meses: o que correu mal ou sobrou no mês passado, o que cai este mês
/// e a época do ano (`PerguntasDoMes`). No fim, a IA (Claude, o modelo do
/// iPhone ou, sem nenhum, as regras) propõe a divisão, que volta ao ecrã de
/// divisão para ser revista antes de guardar.
struct QuestionarioDeDivisaoView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var transacoes: [Transacao]
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    @Query private var metas: [Meta]
    @Query private var definicoes: [DefinicoesDoMes]

    let total: Decimal
    let aoTerminar: (PropostaDeDivisao) -> Void

    @State private var respostas = RespostasDaDivisao.guardadas() ?? RespostasDaDivisao()
    @State private var indice = 0
    @State private var editarPerfil = false
    @State private var perguntasDoMes: [PerguntaDoMes] = []
    @State private var aPensar = false
    @State private var erro: String?

    enum Passo: Int, CaseIterable, Hashable {
        case casa, rendimento, fixos, vida, seguranca, objetivo, poupanca, prioridades, estilo

        var pergunta: String {
            switch self {
            case .casa: String(localized: "Com quem vives?")
            case .rendimento: String(localized: "O teu rendimento é…")
            case .fixos: String(localized: "O que já está comprometido todos os meses?")
            case .vida: String(localized: "Como te deslocas?")
            case .seguranca: String(localized: "Se o rendimento parasse, aguentavas quanto tempo?")
            case .objetivo: String(localized: "O que é mais importante para ti agora?")
            case .poupanca: String(localized: "Quanto queres guardar do que recebes?")
            case .prioridades: String(localized: "Onde não abdicas e onde podes cortar?")
            case .estilo: String(localized: "Como gostas de gerir o mês?")
            }
        }

        /// Uma linha a explicar porquê — perguntar sem dizer para quê tira confiança.
        var porque: String {
            switch self {
            case .casa: String(localized: "Uma casa maior pede mais folga.")
            case .rendimento: String(localized: "Com um rendimento variável, a Lume deixa mais margem.")
            case .fixos: String(localized: "Os compromissos ficam cobertos antes de tudo o resto.")
            case .vida: String(localized: "Um carro a gasolina e um elétrico carregado em casa pesam no mês de formas muito diferentes.")
            case .seguranca: String(localized: "Sem almofada, a Lume dá mais peso ao fundo de emergência.")
            case .objetivo: String(localized: "O teu objetivo decide o peso da poupança.")
            case .poupanca: String(localized: "A poupança sai primeiro, para não ficar para o fim do mês. Escolhe uma opção ou acerta na régua, até 30%.")
            case .prioridades: String(localized: "Protegemos o essencial e apertamos onde disseres.")
            case .estilo: String(localized: "Muda a margem que fica em cada categoria.")
            }
        }
    }

    /// Cada ecrã do questionário.
    enum Etapa: Hashable {
        case resumoDoPerfil
        case perfil(Passo)
        case doMes(Int)
    }

    private var etapas: [Etapa] {
        let perfil: [Etapa] = respostas.perfilRespondidoEm != nil && !editarPerfil
            ? [.resumoDoPerfil]
            : Passo.allCases.map { .perfil($0) }
        return perfil + perguntasDoMes.indices.map { .doMes($0) }
    }

    private var etapa: Etapa { etapas[min(indice, etapas.count - 1)] }
    private var eUltima: Bool { indice >= etapas.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    cabecalho
                    conteudo
                        .id(etapa)
                        .transition(.opacity)
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, Tema.topoDaFolha)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            rodape
        }
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(aPensar)
        .onAppear {
            prepararMes()
            #if DEBUG
            // Capturas: -questionarioEtapa 9 abre já nessa pergunta.
            if let i = CommandLine.arguments.firstIndex(of: "-questionarioEtapa"), CommandLine.arguments.indices.contains(i + 1),
               let n = Int(CommandLine.arguments[i + 1]) {
                indice = min(n, etapas.count - 1)
            }
            #endif
        }
    }

    // MARK: - Cabeçalho e rodapé

    private var titulo: String {
        switch etapa {
        case .resumoDoPerfil: String(localized: "O teu perfil continua assim?")
        case .perfil(let passo): passo.pergunta
        case .doMes(let i): perguntasDoMes[i].texto
        }
    }

    private var porque: String {
        switch etapa {
        case .resumoDoPerfil: String(localized: "Se nada mudou, passamos às perguntas deste mês.")
        case .perfil(let passo): passo.porque
        case .doMes(let i): perguntasDoMes[i].porque
        }
    }

    private var legenda: String {
        let perfil = etapas.filter { if case .doMes = $0 { false } else { true } }.count
        switch etapa {
        case .resumoDoPerfil, .perfil:
            return String(localized: "O teu perfil · \(indice + 1) de \(perfil)")
        case .doMes(let i):
            return String(localized: "Este mês · \(i + 1) de \(perguntasDoMes.count)")
        }
    }

    private var cabecalho: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                // "←" para a pergunta anterior; na primeira, só fechar.
                if indice > 0 {
                    BotaoRedondo(simbolo: "chevron.left", rotulo: "Pergunta anterior") { mudar(-1) }
                        .disabled(aPensar)
                }
                Spacer()
                BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
                    .disabled(aPensar)
            }
            // A mesma geometria do `CabecalhoDeEcra` nas folhas: os botões
            // redondos concêntricos com o canto curvo.
            .frame(minHeight: 40)
            .padding(.horizontal, Tema.topoDaFolha - Tema.margemDoEcra)

            Legenda(legenda)
                .contentTransition(.numericText())
                .padding(.top, 4)
            BarraDeProgresso(fracao: Double(indice + 1) / Double(max(etapas.count, 1)))
            // É a Lumi quem pergunta: pulsa enquanto faz a divisão.
            HStack(alignment: .top, spacing: 12) {
                SeloDaLumi(lado: 40, estado: aPensar ? .aPensar : .repouso)
                    .padding(.top, 2)
                Text(titulo)
                    .font(Tema.fonte(24, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(porque)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rodape: some View {
        VStack(spacing: 8) {
            if let erro {
                Label(erro, systemImage: "exclamationmark.circle")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.negativo)
                    .transition(.deslizarDeCima)
            }
            if etapa == .resumoDoPerfil {
                HStack(spacing: 10) {
                    BotaoLume(titulo: String(localized: "Mudou alguma coisa"), estilo: .secundario) {
                        withAnimation(Tema.Movimento.rapido) {
                            editarPerfil = true
                            indice = 0
                        }
                    }
                    BotaoLume(titulo: String(localized: "Está tudo igual"), simbolo: "checkmark") { mudar(1) }
                }
            } else if eUltima {
                if aPensar {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("A pensar na tua divisão…")
                            .font(Tema.fonte(14, .medium))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                } else {
                    BotaoLume(titulo: "Dividir à minha medida", simbolo: "sparkles") { pedirDivisao() }
                }
            } else {
                // A seta depois do texto: "→" quer dizer avançar.
                Button { mudar(1) } label: {
                    HStack(spacing: 8) {
                        Text("Continuar")
                            .font(Tema.fonte(15, .semibold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(EstiloDeBotaoLume(estilo: .principal))
            }
        }
        .padding(.horizontal, Tema.margemDoEcra)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(Tema.fundo)
        .animation(Tema.Movimento.rapido, value: erro)
        .animation(Tema.Movimento.rapido, value: aPensar)
        .sensoryFeedback(.error, trigger: erro) { _, novo in novo != nil }
    }

    private func mudar(_ delta: Int) {
        let novo = indice + delta
        guard etapas.indices.contains(novo) else { return }
        withAnimation(Tema.Movimento.rapido) { indice = novo }
    }

    /// Escolha simples: marca a opção e passa à pergunta seguinte logo a
    /// seguir, para se ver o ✓ antes de avançar.
    private func escolherEAvancar(_ acao: @escaping () -> Void) {
        acao()
        let atual = indice
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard indice == atual, !eUltima else { return }
            mudar(1)
        }
    }

    // MARK: - Perguntas

    @ViewBuilder
    private var conteudo: some View {
        switch etapa {
        case .resumoDoPerfil:
            resumoDoPerfil
        case .perfil(let passo):
            perguntaDoPerfil(passo)
        case .doMes(let i):
            perguntaDoMes(perguntasDoMes[i])
        }
    }

    private var resumoDoPerfil: some View {
        let linhas: [(String, String)] = [
            (String(localized: "Vives"), respostas.agregado.titulo),
            (String(localized: "Rendimento"), respostas.rendimento.titulo),
            (String(localized: "Contas da casa"), respostas.contasDaCasa.titulo),
            (String(localized: "Casa"), respostas.habitacao > .zero && respostas.contasDaCasa != .outros ? FormatadorDeMoeda.texto(respostas.habitacao) : "—"),
            (String(localized: "Transporte"), tituloDoTransporte),
            (String(localized: "Objetivo"), respostas.objetivo.titulo),
            (String(localized: "Poupar"), respostas.percentagemDePoupanca.map { "\($0)%" } ?? String(localized: "O que sobrar")),
            (String(localized: "Estilo"), respostas.estilo.titulo),
        ]
        return VStack(spacing: 0) {
            ForEach(Array(linhas.enumerated()), id: \.offset) { i, linha in
                HStack(alignment: .firstTextBaseline) {
                    Text(linha.0)
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tintaSuave)
                    Spacer(minLength: 12)
                    Text(linha.1)
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.tinta)
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, 11)
                if i < linhas.count - 1 { Divider().overlay(Tema.separador) }
            }
        }
        .padding(.horizontal, 16)
        .cartao()
    }

    private var temCarro: Bool { respostas.transporte == .carro || respostas.transporte == .ambos }

    private var tituloDoTransporte: String {
        temCarro ? "\(respostas.transporte.titulo) · \(respostas.carro.titulo.lowercased())" : respostas.transporte.titulo
    }

    @ViewBuilder
    private func perguntaDoPerfil(_ passo: Passo) -> some View {
        switch passo {
        case .casa:
            VStack(spacing: 8) {
                ForEach(RespostasDaDivisao.Agregado.allCases, id: \.self) { opcao in
                    escolha(opcao.titulo, selecionada: respostas.agregado == opcao) {
                        escolherEAvancar { respostas.agregado = opcao }
                    }
                }
            }

        case .rendimento:
            VStack(spacing: 8) {
                ForEach(RespostasDaDivisao.Rendimento.allCases, id: \.self) { opcao in
                    escolha(opcao.titulo, selecionada: respostas.rendimento == opcao) {
                        escolherEAvancar { respostas.rendimento = opcao }
                    }
                }
            }

        case .fixos:
            VStack(alignment: .leading, spacing: 14) {
                Text("Quem paga as contas da casa? Renda, luz, água, internet.")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.tintaSuave)
                VStack(spacing: 8) {
                    ForEach(RespostasDaDivisao.QuemPaga.allCases, id: \.self) { opcao in
                        escolha(opcao.titulo, selecionada: respostas.contasDaCasa == opcao) {
                            respostas.contasDaCasa = opcao
                        }
                    }
                }
                Text("E o que pagas tu todos os meses?")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.tintaSuave)
                    .padding(.top, 6)
                VStack(spacing: 0) {
                    if respostas.contasDaCasa != .outros {
                        campoDeValor(respostas.contasDaCasa == .partilhado
                                     ? String(localized: "A tua parte da renda ou prestação")
                                     : String(localized: "Renda ou prestação da casa"), valor: $respostas.habitacao)
                        Divider().overlay(Tema.separador)
                    }
                    campoDeValor(String(localized: "Créditos e outras dívidas"), valor: $respostas.dividas)
                    Divider().overlay(Tema.separador)
                    campoDeValor(String(localized: "Seguros (casa, carro, saúde)"), valor: $respostas.seguros)
                }
                .padding(.horizontal, 16)
                .cartao()

                let ativas = recorrentes.filter(\.ativa)
                if !ativas.isEmpty {
                    Text("A Lume já conhece estas contas fixas:")
                        .font(Tema.fonte(13, .medium))
                        .foregroundStyle(Tema.tintaSuave)
                    VStack(spacing: 0) {
                        ForEach(ativas) { recorrente in
                            HStack {
                                Text(recorrente.nome)
                                    .font(Tema.fonte(14))
                                    .foregroundStyle(Tema.tinta)
                                Spacer()
                                Text(FormatadorDeMoeda.texto(recorrente.valor))
                                    .font(Tema.fonte(14, .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Tema.tinta)
                            }
                            .padding(.vertical, 11)
                            if recorrente.persistentModelID != ativas.last?.persistentModelID {
                                Divider().overlay(Tema.separador)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .cartao()
                }
            }

        case .vida:
            VStack(alignment: .leading, spacing: 8) {
                ForEach(RespostasDaDivisao.Transporte.allCases, id: \.self) { opcao in
                    escolha(opcao.titulo, selecionada: respostas.transporte == opcao) {
                        withAnimation(Tema.Movimento.rapido) { respostas.transporte = opcao }
                    }
                }
                if temCarro {
                    Text("Que carro?")
                        .font(Tema.fonte(13, .medium))
                        .foregroundStyle(Tema.tintaSuave)
                        .padding(.top, 10)
                    ForEach(RespostasDaDivisao.Carro.allCases, id: \.self) { opcao in
                        escolha(opcao.titulo, selecionada: respostas.carro == opcao) {
                            respostas.carro = opcao
                        }
                    }
                }
                if respostas.transporte != .nenhum {
                    VStack(alignment: .leading, spacing: 6) {
                        campoDeValor(String(localized: "Quanto gastas por mês a deslocar-te?"), valor: $respostas.gastoComTransporte)
                        Text(respostas.carro == .eletricoEmCasa && respostas.transporte == .carro
                             ? String(localized: "Combustível, carregamentos, passe, portagens. Se carregas em casa e não pagas mais nada, deixa 0.")
                             : String(localized: "Combustível, carregamentos, passe, portagens. Deixa 0 se não sabes."))
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                            .padding(.bottom, 10)
                    }
                    .padding(.horizontal, 16)
                    .cartao()
                    .padding(.top, 8)
                }
                Toggle(isOn: $respostas.animais) {
                    Text("Tenho animais de estimação")
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                }
                .tint(Tema.dourado)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .cartao(raio: Tema.Raio.campo)
                .padding(.top, 8)
            }

        case .seguranca:
            VStack(spacing: 8) {
                ForEach([(0, String(localized: "Ainda não tenho almofada")), (2, String(localized: "Um ou dois meses")),
                         (4, String(localized: "Três a cinco meses")), (6, String(localized: "Seis meses ou mais"))], id: \.0) { meses, titulo in
                    escolha(titulo, selecionada: respostas.mesesDeEmergencia == meses) {
                        escolherEAvancar { respostas.mesesDeEmergencia = meses }
                    }
                }
            }

        case .objetivo:
            VStack(spacing: 8) {
                ForEach(RespostasDaDivisao.Objetivo.allCases, id: \.self) { opcao in
                    escolha(opcao.titulo, selecionada: respostas.objetivo == opcao) {
                        // "Juntar para um objetivo" pede ainda qual: aí não avança sozinho.
                        if opcao == .meta, !metas.isEmpty {
                            respostas.objetivo = opcao
                        } else {
                            escolherEAvancar { respostas.objetivo = opcao }
                        }
                    }
                }
                if respostas.objetivo == .meta, !metas.isEmpty {
                    Text("Qual objetivo?")
                        .font(Tema.fonte(13, .medium))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                    ForEach(metas) { meta in
                        escolha(meta.nome, selecionada: respostas.metaEscolhida == meta.nome) {
                            escolherEAvancar { respostas.metaEscolhida = meta.nome }
                        }
                    }
                }
            }

        case .poupanca:
            VStack(spacing: 8) {
                reguaDaPoupanca
                ForEach([5, 10, 15, 20, 30], id: \.self) { pct in
                    escolha("\(pct)%",
                            detalhe: FormatadorDeMoeda.texto(AjusteDaDivisao.inteiro(total * Decimal(pct) / 100)),
                            selecionada: respostas.percentagemDePoupanca == pct) {
                        respostas.percentagemDePoupanca = pct
                    }
                }
                escolha(String(localized: "O que sobrar"), detalhe: String(localized: "No fim do mês"), selecionada: respostas.percentagemDePoupanca == nil) {
                    escolherEAvancar { respostas.percentagemDePoupanca = nil }
                }
                Text("Sobre \(FormatadorDeMoeda.texto(total)) recebidos.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

        case .prioridades:
            VStack(spacing: 0) {
                ForEach(categorias) { categoria in
                    linhaDePrioridade(categoria)
                    if categoria.id != categorias.last?.id {
                        Divider().overlay(Tema.separador)
                    }
                }
            }
            .padding(.horizontal, 16)
            .cartao()

        case .estilo:
            VStack(spacing: 8) {
                ForEach(RespostasDaDivisao.Estilo.allCases, id: \.self) { opcao in
                    escolha(opcao.titulo, detalhe: opcao.detalhe, selecionada: respostas.estilo == opcao) {
                        escolherEAvancar { respostas.estilo = opcao }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func perguntaDoMes(_ pergunta: PerguntaDoMes) -> some View {
        switch pergunta.tipo {
        case .escolha(let opcoes):
            VStack(spacing: 8) {
                ForEach(opcoes, id: \.id) { opcao in
                    escolha(opcao.titulo, selecionada: respostas.respostasDoMes[pergunta.id] == opcao.id) {
                        escolherEAvancar { respostas.respostasDoMes[pergunta.id] = opcao.id }
                    }
                }
            }
        case .valor:
            HStack {
                Text("Pôr de parte")
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                Spacer(minLength: 8)
                CampoDeEuros(valor: Binding(
                    get: { respostas.respostasDoMes[pergunta.id].flatMap { AjusteDaDivisao.decimal($0) } ?? .zero },
                    set: { respostas.respostasDoMes[pergunta.id] = PedidoDeDivisao.euros($0) }
                ))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .cartao()
        case .texto:
            VStack(alignment: .leading, spacing: 10) {
                TextField(
                    text: Binding(
                        get: { respostas.respostasDoMes[pergunta.id] ?? "" },
                        set: { respostas.respostasDoMes[pergunta.id] = $0 }
                    ),
                    prompt: Text("Ex.: faço anos, o carro vai à revisão, vou ter visitas…").foregroundStyle(Tema.placeholder),
                    axis: .vertical
                ) {
                    Text("Nota")
                }
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
                .lineLimit(4...8)
                .padding(16)
                .cartao()
                Text("Opcional. Fica neste iPhone para a próxima divisão.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
    }

    // MARK: - Peças

    /// A régua: de 1% a 30%, de 1 em 1, com o valor em euros ao lado.
    private var reguaDaPoupanca: some View {
        let atual = respostas.percentagemDePoupanca ?? 0
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(atual > 0 ? "\(atual)%" : String(localized: "O que sobrar"))
                    .font(Tema.fonte(28, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tinta)
                    .contentTransition(.numericText())
                Spacer()
                if atual > 0 {
                    Text("\(FormatadorDeMoeda.texto(AjusteDaDivisao.inteiro(total * Decimal(atual) / 100))) por mês")
                        .font(Tema.fonte(14, .medium))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tintaSuave)
                }
            }
            Slider(
                value: Binding(
                    get: { Double(atual) },
                    set: { respostas.percentagemDePoupanca = Int($0.rounded()) == 0 ? nil : Int($0.rounded()) }
                ),
                in: 0...Double(RespostasDaDivisao.poupancaMaxima),
                step: 1
            ) {
                Text("Percentagem a poupar")
            } minimumValueLabel: {
                Text("0%").font(Tema.fonte(12)).foregroundStyle(Tema.tintaSuave)
            } maximumValueLabel: {
                Text("30%").font(Tema.fonte(12)).foregroundStyle(Tema.tintaSuave)
            }
            .tint(Tema.dourado)
            .sensoryFeedback(.selection, trigger: atual)
        }
        .padding(16)
        .cartao()
        .padding(.bottom, 6)
        .animation(Tema.Movimento.rapido, value: atual)
    }

    /// Uma opção a toda a largura, empilhada com as outras.
    private func escolha(_ titulo: String, detalhe: String? = nil, selecionada: Bool, acao: @escaping () -> Void) -> some View {
        Button {
            withAnimation(Tema.Movimento.rapido) { acao() }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo)
                        .font(Tema.fonte(15, selecionada ? .semibold : .regular))
                        .foregroundStyle(selecionada ? Tema.ouro : AnyShapeStyle(Tema.tinta))
                    if let detalhe {
                        Text(detalhe)
                            .font(Tema.fonte(12))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: selecionada ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(selecionada ? Tema.ouro : AnyShapeStyle(Tema.placeholder))
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: detalhe == nil ? 52 : 64, alignment: .leading)
            .contentShape(Rectangle())
            .cartao(selecionada ? Tema.areia : Tema.superficie, raio: Tema.Raio.campo)
        }
        .buttonStyle(EscalaAoTocar())
        .sensoryFeedback(.selection, trigger: selecionada) { _, novo in novo }
        .accessibilityAddTraits(selecionada ? [.isSelected] : [])
    }

    private func campoDeValor(_ titulo: String, valor: Binding<Decimal>) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tinta)
            Spacer(minLength: 8)
            CampoDeEuros(valor: valor)
        }
        .padding(.vertical, 10)
    }

    private func linhaDePrioridade(_ categoria: Categoria) -> some View {
        let atual = respostas.prioridades[categoria.nome] ?? .normal
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                IconeDeCategoria(categoria: categoria, lado: 30)
                Text(categoria.nome.traduzido)
                    .font(Tema.fonte(14, .medium))
                    .foregroundStyle(Tema.tinta)
            }
            HStack(spacing: 6) {
                ForEach(RespostasDaDivisao.Prioridade.allCases, id: \.self) { opcao in
                    Button {
                        withAnimation(Tema.Movimento.rapido) { respostas.prioridades[categoria.nome] = opcao }
                    } label: {
                        Text(opcao.titulo)
                            .font(Tema.fonte(12, atual == opcao ? .semibold : .regular))
                            .foregroundStyle(atual == opcao ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(atual == opcao ? Tema.areia : Tema.bege,
                                        in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(EscalaAoTocar())
                    .sensoryFeedback(.selection, trigger: atual == opcao) { _, novo in novo }
                    .accessibilityLabel("\(categoria.nome.traduzido): \(opcao.titulo)")
                    .accessibilityAddTraits(atual == opcao ? [.isSelected] : [])
                }
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - Pedir a divisão

    private func pedirDivisao() {
        erro = nil
        aPensar = true
        if respostas.perfilRespondidoEm == nil || editarPerfil { respostas.perfilRespondidoEm = .now }
        respostas.mesDasRespostas = RespostasDaDivisao.chaveDoMes(.now)
        // A nota livre antiga deu lugar a "Há alguma coisa diferente este mês?".
        respostas.nota = ""
        respostas.guardar()
        let contexto = contextoDaDivisao()
        let respostas = respostas
        Task {
            do {
                let proposta = try await DivisaoComRecurso.padrao().propor(respostas, contexto: contexto)
                aoTerminar(proposta)
                dismiss()
            } catch {
                erro = String(localized: "Não consegui fazer a divisão. Tenta outra vez.")
                aPensar = false
            }
        }
    }

    /// Os factos da app: média dos últimos 3 meses completos, contas fixas
    /// ativas por categoria e o que falta a cada objetivo.
    private func contextoDaDivisao() -> ContextoDaDivisao {
        let calendario = Calendar.current
        let inicioDoMes = calendario.dateInterval(of: .month, for: .now)?.start ?? .now
        let inicio = calendario.date(byAdding: .month, value: -3, to: inicioDoMes) ?? inicioDoMes
        let recentes = transacoes.filter { $0.tipo == .despesa && $0.data >= inicio && $0.data < inicioDoMes }

        let categoriasNoContexto = categorias.map { categoria in
            let gasto = recentes
                .filter { $0.categoria?.persistentModelID == categoria.persistentModelID }
                .reduce(Decimal.zero) { $0 + $1.valor }
            let fixos = recorrentes
                .filter { $0.ativa && $0.categoria?.persistentModelID == categoria.persistentModelID }
                .reduce(Decimal.zero) { $0 + $1.valor }
            return ContextoDaDivisao.CategoriaNoContexto(
                nome: categoria.nome,
                limiteAtual: categoria.orcamentoMensal,
                mediaGasta: (gasto / 3).arredondadoACentimos(),
                fixos: fixos
            )
        }
        let metasNoContexto = metas.compactMap { meta -> ContextoDaDivisao.MetaNoContexto? in
            let falta = meta.valorAlvo - meta.valorPoupado
            guard falta > .zero else { return nil }
            let meses = meta.dataLimite.flatMap {
                calendario.dateComponents([.month], from: .now, to: $0).month
            }.map { max($0, 1) }
            return .init(nome: meta.nome, falta: falta, mesesAtePrazo: meses)
        }
        return ContextoDaDivisao(total: total, categorias: categoriasNoContexto, metas: metasNoContexto, perguntasDoMes: perguntasDoMes)
    }

    /// As perguntas deste mês, a partir do mês passado, das contas fixas,
    /// das metas e do rendimento. As respostas de outro mês não contam.
    private func prepararMes() {
        let calendario = Calendar.current
        let agora = Date.now
        if respostas.mesDasRespostas != RespostasDaDivisao.chaveDoMes(agora) {
            respostas.respostasDoMes = [:]
        }
        let anterior = calendario.date(byAdding: .month, value: -1, to: agora) ?? agora
        let anoAnterior = calendario.component(.year, from: anterior)
        let mesAnterior = calendario.component(.month, from: anterior)

        let doMesAnterior = transacoes.filter {
            $0.tipo == .despesa && calendario.isDate($0.data, equalTo: anterior, toGranularity: .month)
        }
        let categoriasAnteriores = categorias.compactMap { categoria -> PerguntasDoMes.CategoriaNoMesAnterior? in
            guard let limite = categoria.limite(ano: anoAnterior, mes: mesAnterior), limite > .zero else { return nil }
            let gasto = doMesAnterior
                .filter { $0.categoria?.persistentModelID == categoria.persistentModelID }
                .reduce(Decimal.zero) { $0 + $1.valor }
            return .init(nome: categoria.nome, limite: limite, gasto: gasto)
        }
        let fidelizacoes = recorrentes
            .filter { $0.ativa && $0.fimDaFidelizacao.map { calendario.isDate($0, equalTo: agora, toGranularity: .month) } == true }
            .map(\.nome)
        let metasComPrazo = metas.compactMap { meta -> PerguntasDoMes.MetaComPrazo? in
            guard let prazo = meta.dataLimite, prazo > agora, meta.valorAlvo > meta.valorPoupado else { return nil }
            let meses = max(1, calendario.dateComponents([.month], from: agora, to: prazo).month ?? 1)
            guard meses <= 12 else { return nil }
            return .init(nome: meta.nome, porMes: ((meta.valorAlvo - meta.valorPoupado) / Decimal(meses)).arredondadoACentimos())
        }
        let habitual = definicoes.first { $0.ano == anoAnterior && $0.mes == mesAnterior }?.rendimentoEsperado

        perguntasDoMes = PerguntasDoMes.gerar(.init(
            hoje: agora,
            categoriasMesAnterior: categoriasAnteriores,
            fidelizacoesAAcabar: fidelizacoes,
            metasComPrazo: metasComPrazo,
            rendimento: .init(variavel: respostas.rendimento == .variavel, habitual: habitual, recebido: total)
        ), calendario: calendario)
    }
}

#Preview {
    QuestionarioDeDivisaoView(total: 1450) { _ in }
        .modelContainer(ContentorDeDados.emMemoria())
}

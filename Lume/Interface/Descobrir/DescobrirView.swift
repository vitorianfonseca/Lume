import SwiftUI

/// O separador Descobrir: o mundo à volta do teu dinheiro.
struct DescobrirView: View {
    @Environment(EstadoDoDescobrir.self) private var estado
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var caminho = NavigationPath()
    /// O valor do destaque sobe de 0 na primeira vez que o ecrã aparece.
    @State private var valorMostrado: Decimal = 0
    /// Sem respostas, o Descobrir começa pelo questionário: sem saber se a
    /// pessoa trabalha ou entrega IRS, não há nada certo para lhe mostrar.
    @State private var aResponder = false
    @AppStorage("descobrirAbriuQuestionario") private var jaAbriuQuestionario = false

    private let colunas = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    /// Os temas da grelha: Apoios já tem o destaque, Explica tem cartão próprio.
    private let temasDaGrelha: [TemaDoDescobrir] = TemaDoDescobrir.allCases.filter { $0 != .apoios && $0 != .explica }

    var body: some View {
        NavigationStack(path: $caminho) {
            ScrollView {
                VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
                    CabecalhoDeEcra(legenda: "O mundo à volta do teu dinheiro", titulo: "Descobrir") {
                        BotaoDeExplicacao(titulo: "Descobrir", pontos: [
                            PontoDeExplicacao("checklist", "Umas perguntas rápidas", "Respondes ao questionário e a Lume mostra a que podes ter direito."),
                            PontoDeExplicacao("eurosign", "Valores estimados", "O valor é estimado a partir das tuas respostas. Quanto mais respondes, mais certa fica a estimativa."),
                            PontoDeExplicacao("lock", "Só no teu iPhone", "As respostas não saem do teu iPhone."),
                            PontoDeExplicacao("text.viewfinder", "Explica-me isto", "Fotografa uma carta, fatura ou contrato e percebe o que diz."),
                        ])
                    }

                    if estado.erro != nil {
                        EstadoVazio(
                            ilustracao: .lupa,
                            titulo: String(localized: "Não foi possível carregar as regras"),
                            texto: String(localized: "Volta a tentar depois de atualizar a app.")
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                    } else {
                        destaque.entrada(0)
                        proximosPrazos.entrada(1)
                        grelhaDeTemas.entrada(2)
                        AvisoInformativo().entrada(3)
                    }
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(Tema.fundo)
            .navigationTitle("Descobrir")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: TemaDoDescobrir.self) { tema in
                Self.destino(tema)
            }
            .navigationDestination(for: Guia.self) { GuiaView(guia: $0) }
            .navigationDestination(for: ResultadoDeDireito.self) { DetalheDoDireitoView(resultado: $0) }
        }
        .onAppear {
            atenderPedido()
            mostrarValor()
            abrirQuestionarioNaPrimeiraVez()
            #if DEBUG
            // Capturas de ecrã: `-pergunta situacao` abre o questionário nela.
            if CommandLine.arguments.contains("-pergunta") { aResponder = true }
            #endif
        }
        .fullScreenCover(isPresented: $aResponder) {
            if let pacote = estado.pacote {
                QuestionarioView(pacote: pacote)
            }
        }
        .onChange(of: estado.temaPedido) { atenderPedido() }
        .onChange(of: estado.resultado.valorEstimadoMaximo) { mostrarValor() }
    }

    /// O ecrã de cada tema.
    @ViewBuilder
    static func destino(_ tema: TemaDoDescobrir) -> some View {
        switch tema {
        case .apoios: ApoiosView()
        case .recupera: RecuperaView()
        case .irs: IRSView()
        case .trabalho: TrabalhoView()
        case .casa: CasaView()
        case .poupar, .momentos, .contratos, .protecao: TemaView(tema: tema)
        case .explica: ExplicaView()
        }
    }

    /// Um aviso "Para ti" do Resumo pede um tema: abre-o por cima do hub.
    private func atenderPedido() {
        guard let tema = estado.temaPedido else { return }
        caminho = NavigationPath([tema])
        estado.temaPedido = nil
    }

    private func abrirQuestionarioNaPrimeiraVez() {
        guard !jaAbriuQuestionario, estado.pacote != nil, estado.progressoDoQuestionario == 0,
              estado.temaPedido == nil, caminho.isEmpty else { return }
        jaAbriuQuestionario = true
        aResponder = true
    }

    private func abrir(_ tema: TemaDoDescobrir) {
        caminho = NavigationPath([tema])
    }

    /// O valor encontrado roda os algarismos ao chegar — curto, para não
    /// fazer esperar pelo número que interessa.
    private func mostrarValor() {
        let valor = estado.resultado.valorEstimadoMaximo
        guard valorMostrado != valor else { return }
        withAnimation(Tema.Movimento.ou(.smooth(duration: 0.45).delay(0.1), reduzir: reduzirMovimento)) {
            valorMostrado = valor
        }
    }

    /// Quantas das perguntas visíveis ainda não têm resposta.
    private var perguntasEmFalta: Int {
        guard let pacote = estado.pacote else { return 0 }
        return Questionario.visiveis(pacote, estado.respostas).filter { estado.respostas[$0.id] == nil }.count
    }

    // MARK: - Destaque

    private var destaque: some View {
        let resultado = estado.resultado
        let valor = resultado.valorEstimadoMaximo
        let progresso = estado.progressoDoQuestionario
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Legenda("Apoios e direitos")
                    if valor > 0 {
                        Text("Podes ter direito a até")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                            .padding(.top, 6)
                        ValorEmEuros(valor: valorMostrado, tamanho: 42, emEuros: true)
                        Text("por ano · estimativa")
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                    } else {
                        Text(progresso > 0 ? String(localized: "Continua de onde ficaste") : String(localized: "Descobre a que tens direito"))
                            .font(Tema.fonte(22, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                        Text("Umas perguntas rápidas, só no teu iPhone.")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Ilustracao(tipo: valor > 0 ? .frasco : .lupa, escala: 0.56)
                    .padding(.trailing, -12)
            }

            if valor > 0 {
                HStack(spacing: 8) {
                    contador(resultado.temDireito.count, "confirmados", simbolo: "checkmark.seal.fill")
                    let porConfirmar = resultado.quase.count + resultado.talvez.count
                    if porConfirmar > 0 {
                        contador(porConfirmar, "por confirmar", simbolo: "questionmark.circle")
                    }
                }
            }

            // A barra só se percebe com legenda: diz que mede o questionário
            // (não um valor em euros) e quantas perguntas faltam.
            if progresso > 0 && progresso < 1 {
                let percentagem = Int((progresso * 100).rounded())
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Questionário respondido")
                            .font(Tema.fonte(12, .medium))
                            .foregroundStyle(Tema.tinta)
                        Spacer(minLength: 8)
                        Text("\(percentagem)%")
                            .font(Tema.fonte(12, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.castanho)
                            .numeroAnimado(Double(percentagem))
                    }
                    BarraDeProgresso(fracao: progresso, altura: 5, trilho: Tema.superficie.opacity(0.8))
                    let faltam = perguntasEmFalta
                    if faltam > 0 {
                        Text(faltam == 1
                             ? String(localized: "Falta 1 pergunta")
                             : String(localized: "Faltam \(faltam) perguntas"))
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Questionário \(percentagem) por cento respondido"))
            }

            BotaoLume(
                titulo: valor > 0 ? String(localized: "Ver os apoios") : (progresso > 0 ? String(localized: "Continuar") : String(localized: "Começar")),
                simbolo: "arrow.right",
                fundoPersonalizado: Tema.superficie
            ) {
                // Com perguntas por responder, o botão leva às perguntas.
                if valor > 0 { abrir(.apoios) } else { aResponder = true }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    private func contador(_ numero: Int, _ texto: LocalizedStringKey, simbolo: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: simbolo)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Tema.castanho)
            Text("\(numero)")
                .font(Tema.fonte(13, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
            Text(texto)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(.horizontal, 11)
        .frame(height: 30)
        .background(Tema.superficie.opacity(0.75), in: Capsule())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Próximos prazos

    @ViewBuilder
    private var proximosPrazos: some View {
        let prazos = Array(estado.prazos.prefix(6))
        if !prazos.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                TituloDeSeccao(titulo: "Próximos prazos")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(prazos) { marcado in
                            Button { abrir(marcado.prazo.tema) } label: {
                                CartaoDePrazo(marcado: marcado)
                            }
                            .buttonStyle(ToqueDeCartao())
                        }
                    }
                    .scrollTargetLayout()
                    // Espaço para as sombras, que a ScrollView cortaria.
                    .padding(.vertical, 14)
                }
                .scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, Tema.margemDoEcra, for: .scrollContent)
                .padding(.horizontal, -Tema.margemDoEcra)
                .padding(.vertical, -6)
            }
        }
    }

    // MARK: - Temas

    private var grelhaDeTemas: some View {
        VStack(alignment: .leading, spacing: 16) {
            TituloDeSeccao(titulo: "Temas")
            Button { abrir(.explica) } label: { cartaoExplica }
                .buttonStyle(ToqueDeCartao())
            LazyVGrid(columns: colunas, spacing: 14) {
                ForEach(temasDaGrelha) { tema in
                    Button { abrir(tema) } label: {
                        CartaoDeTema(tema: tema)
                    }
                    .buttonStyle(ToqueDeCartao())
                }
            }
        }
    }

    /// "Explica-me isto" é uma ferramenta, não um tema: tem cartão largo.
    private var cartaoExplica: some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Explica-me isto")
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Fotografa uma carta e percebe o que diz.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 5) {
                    Text("Experimentar")
                    Image(systemName: "arrow.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .font(Tema.fonte(13, .semibold))
                .foregroundStyle(Tema.castanho)
                .padding(.top, 6)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Ilustracao(tipo: .balao, escala: 0.56)
                .padding(.trailing, -14)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
    }
}

/// Um prazo no carrossel do Descobrir: folha de calendário, o que é e
/// quanto falta.
///
/// Era 164 × 146: com três linhas de título o texto passava o cartão e era
/// cortado. Agora cabem três linhas e o "quando" fica sempre no fundo,
/// alinhado entre cartões. O padding de 18 acompanha o canto de 24.
struct CartaoDePrazo: View {
    let marcado: PrazoMarcado

    var body: some View {
        let urgente = marcado.diasAte <= 7
        VStack(alignment: .leading, spacing: 0) {
            FolhaDeCalendario(data: marcado.data, urgente: urgente, lado: 40)
            Text(marcado.prazo.titulo)
                .font(Tema.fonte(15, .semibold))
                .foregroundStyle(Tema.tinta)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
                .padding(.top, 12)
            Spacer(minLength: 6)
            Text(textoDeQuando(marcado.diasAte))
                .font(Tema.fonte(12, urgente ? .semibold : .regular))
                .foregroundStyle(urgente ? Tema.aviso : Tema.tintaSuave)
                .lineLimit(1)
        }
        .padding(18)
        .frame(width: 200, height: 172, alignment: .topLeading)
        .cartao()
        .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
        .accessibilityElement(children: .combine)
    }
}

/// Um prazo numa lista: folha de calendário, título e quanto falta.
struct LinhaDePrazo: View {
    let marcado: PrazoMarcado
    var mostrarSeta = true

    var body: some View {
        let urgente = marcado.diasAte <= 7
        HStack(spacing: 14) {
            FolhaDeCalendario(data: marcado.data, urgente: urgente, lado: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(marcado.prazo.titulo)
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.leading)
                Text(textoDeQuando(marcado.diasAte))
                    .font(Tema.fonte(12, urgente ? .semibold : .regular))
                    .foregroundStyle(urgente ? Tema.aviso : Tema.tintaSuave)
            }
            Spacer(minLength: 0)
            if mostrarSeta {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.tintaFosca)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

import AuthenticationServices
import SwiftUI
import SwiftData
import UserNotifications

/// Os primeiros passos: boas-vindas e uma configuração em quatro passos —
/// a conta e o saldo, o que entra por mês, as contas fixas e os avisos —
/// para o número de cada dia bater certo logo no primeiro dia. Tudo se pode
/// saltar: um passo de cada vez ("Saltar este passo") ou tudo de uma vez
/// ("Saltar", no canto). Não há contas da Lume: "Continuar com a Apple" é
/// opcional e só traz o nome (`SessaoApple`); o resto fica no iPhone e no
/// iCloud.
///
/// Regras de todos os passos: conteúdo em cima (ou centrado, nos ecrãs de
/// marca), a ação principal ancorada em baixo com as secundárias em texto
/// por baixo, e voltar a partir do segundo ecrã.
struct BoasVindasView: View {
    private enum Passo: String {
        case boasVindas
        case ritmo, mes, contasFixas, notificacoes, pronto
    }

    @Environment(\.modelContext) private var contexto
    @Query private var contas: [Conta]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var definicoes: [DefinicoesDoMes]
    @Query private var recorrentes: [Recorrente]

    let aoComecar: () -> Void

    @State private var passo = Passo.boasVindas
    /// Os passos por onde se passou, para o voltar regressar ao certo.
    @State private var historico: [Passo] = []
    /// Para onde desliza o passo seguinte (avançar entra pela direita).
    @State private var aAvancar = true

    @AppStorage("nomeDePerfil") private var nomeDePerfil = "O teu nome"
    @Environment(\.colorScheme) private var esquema

    @State private var nome = ""
    @State private var nomeDaConta = "Conta principal"
    @State private var saldo = Decimal.zero
    /// A conta criada no primeiro passo, para voltar atrás e corrigir sem
    /// criar outra.
    @State private var contaCriada: Conta?
    @State private var rendimento = Decimal.zero
    @State private var poupanca = Decimal.zero
    @State private var contasFixas = ContaFixaSugerida.comuns
    @State private var abrirGuiaDoApplePay = false
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    /// A entrada da marca (logo, frase e promessas), uma vez ao abrir.
    @State private var marcaVisivel = false
    /// O mesmo no ecrã final: o título escreve-se e o logo assenta.
    @State private var prontoVisivel = false

    var body: some View {
        VStack(spacing: 0) {
            // O topo não se mexe entre passos: só o título troca, em
            // esbatido, e as barras de progresso enchem-se. Assim a
            // mudança de passo lê-se como uma página, não como um ecrã
            // inteiro a voar.
            barraDoTopo
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 4)

            if indiceDoPasso != nil {
                tituloDoPasso
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    .transition(emSequencia())
            }

            ZStack {
                pagina
                    .id(passo)
                    .transition(transicaoDaPagina)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            ZStack {
                rodape
                    .id(passo)
                    .transition(emSequencia())
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 8)
            .padding(.bottom, 8)
        }
        .background(Tema.fundo)
        #if DEBUG
        // Capturas de ecrã: `-passoDeBoasVindas contasFixas` abre nesse passo.
        .onAppear {
            let argumentos = CommandLine.arguments
            if let i = argumentos.firstIndex(of: "-passoDeBoasVindas"), argumentos.indices.contains(i + 1),
               let destino = Passo(rawValue: argumentos[i + 1]) {
                passo = destino
            }
            // Gravações: `-demoDeBoasVindas` avança sozinho, para ver as
            // mudanças de passo sem tocar.
            if argumentos.contains("-demoDeBoasVindas") {
                Task {
                    for destino in [Passo.ritmo, .mes, .contasFixas, .notificacoes, .pronto] {
                        try? await Task.sleep(for: .seconds(1.5))
                        ir(para: destino)
                    }
                    try? await Task.sleep(for: .seconds(2))
                    concluir()
                }
            }
        }
        #endif
    }

    private var ecraDeMarca: Bool { passo == .boasVindas || passo == .pronto }

    @ViewBuilder
    private var conteudo: some View {
        switch passo {
        case .boasVindas: boasVindas
        case .ritmo: ritmo
        case .mes: mes
        case .contasFixas: contasFixasSugeridas
        case .notificacoes: notificacoes
        case .pronto: pronto
        }
    }

    // MARK: - Navegação

    private func ir(para destino: Passo) {
        aAvancar = true
        esconderTeclado()
        withAnimation(Self.mudancaDePasso) {
            historico.append(passo)
            passo = destino
        }
    }

    private func voltar() {
        aAvancar = false
        esconderTeclado()
        withAnimation(Self.mudancaDePasso) {
            passo = historico.popLast() ?? .boasVindas
        }
    }

    // MARK: - Peças comuns

    private var legendaDoPasso: (String, String) {
        switch passo {
        case .boasVindas: (String(localized: "Boas-vindas à Lume"), String(localized: "Menos contas na cabeça. Mais espaço para viver."))
        case .ritmo: (String(localized: "Passo 1 de 4"), String(localized: "Ao teu ritmo"))
        case .mes: (String(localized: "Passo 2 de 4"), String(localized: "O teu mês"))
        case .contasFixas: (String(localized: "Passo 3 de 4"), String(localized: "Contas fixas"))
        case .notificacoes: (String(localized: "Passo 4 de 4"), String(localized: "Só o que importa"))
        case .pronto: (String(localized: "O teu espaço está pronto"), String(localized: "Tudo pronto, \(nomeParaSaudacao)"))
        }
    }

    private var nomeParaSaudacao: String {
        let limpo = nome.trimmingCharacters(in: .whitespaces)
        if !limpo.isEmpty { return limpo }
        return nomeDePerfil == "O teu nome" ? String(localized: "estás em casa") : nomeDePerfil
    }

    /// Sem ressalto. A página que sai e a que entra nunca se sobrepõem: a
    /// antiga recua para o desfoque depressa e só depois a nova sai dele,
    /// com um deslize pequeno para o lado para onde se andou, e o título
    /// escreve-se letra a letra. Dois textos a cruzar-se lêem-se como lixo.
    private static let mudancaDePasso = Animation.smooth(duration: 0.45)
    private static let saida = Animation.easeIn(duration: 0.14)
    private static let chegada = Animation.smooth(duration: 0.45).delay(0.1)

    /// A troca em sequência, para o rodapé e a barra do título. Com
    /// "Reduzir movimento", só esbatidos.
    private func emSequencia() -> AnyTransition {
        guard !reduzirMovimento else { return .opacity }
        return .asymmetric(
            insertion: AnyTransition(Revelacao(desfoque: 6)).animation(Self.chegada),
            removal: AnyTransition(Revelacao(desfoque: 6)).animation(Self.saida)
        )
    }

    private var transicaoDaPagina: AnyTransition {
        guard !reduzirMovimento else { return .opacity }
        return .asymmetric(
            insertion: AnyTransition(Revelacao(deslocamento: aAvancar ? 28 : -28)).animation(Self.chegada),
            removal: AnyTransition(Revelacao(deslocamento: aAvancar ? -12 : 12, desfoque: 6)).animation(Self.saida)
        )
    }

    private var transicaoDoTitulo: AnyTransition {
        guard !reduzirMovimento else { return .opacity }
        return .asymmetric(
            insertion: AnyTransition(TextoQueSurge()).animation(.smooth(duration: 0.7).delay(0.08)),
            removal: AnyTransition(Revelacao(desfoque: 6)).animation(Self.saida)
        )
    }

    /// Cada passo numa página própria, com o seu scroll (volta sempre ao
    /// topo ao mudar de passo).
    private var pagina: some View {
        GeometryReader { geometria in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    conteudo
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 4)
                .padding(.bottom, 24)
                // Os ecrãs de marca ficam centrados na vertical;
                // os formulários começam em cima, junto ao cabeçalho.
                .frame(
                    maxWidth: .infinity,
                    minHeight: geometria.size.height,
                    alignment: ecraDeMarca ? .center : .top
                )
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    /// Voltar à esquerda (a partir do segundo ecrã) e "Saltar" à direita
    /// nos passos de configuração.
    private var barraDoTopo: some View {
        HStack {
            if passo != .boasVindas {
                BotaoRedondo(simbolo: "chevron.left", rotulo: "Voltar", acao: voltar)
                    .transition(.opacity)
            }
            Spacer()
            if indiceDoPasso != nil {
                // Para quem prefere descobrir sozinho: entra já, com o que
                // tiver escrito até aqui.
                Button("Saltar") { concluir() }
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(minHeight: 44)
                    .accessibilityHint(Text("Entra na app sem acabar a configuração"))
                    .transition(.opacity)
            }
        }
        .frame(minHeight: 44)
    }

    private var tituloDoPasso: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack(alignment: .leading) {
                VStack(alignment: .leading, spacing: 4) {
                    Legenda(legendaDoPasso.0)
                    Text(legendaDoPasso.1)
                        .font(Tema.fonte(28, .bold))
                        .tracking(-0.4)
                        .foregroundStyle(Tema.tinta)
                        .accessibilityAddTraits(.isHeader)
                }
                .id(passo)
                .transition(transicaoDoTitulo)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let indice = indiceDoPasso {
                // As barrinhas de progresso dos passos.
                HStack(spacing: 6) {
                    ForEach(0..<4, id: \.self) { posicao in
                        Capsule()
                            .fill(Tema.separador)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(Tema.douradoBotao)
                                    .frame(maxWidth: posicao <= indice ? .infinity : 0)
                            }
                            .frame(height: 3)
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }

    private func esconderTeclado() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var indiceDoPasso: Int? {
        switch passo {
        case .ritmo: 0
        case .mes: 1
        case .contasFixas: 2
        case .notificacoes: 3
        default: nil
        }
    }

    /// O rodapé fixo: a ação principal (um só dourado) e, por baixo, as
    /// alternativas discretas em texto.
    @ViewBuilder
    private var rodape: some View {
        VStack(spacing: 2) {
            switch passo {
            case .boasVindas:
                BotaoLume(titulo: "Começar") { ir(para: .ritmo) }
                // Opcional: só traz o nome. Quem não quiser, começa à mesma.
                SignInWithAppleButton(.continue) { pedido in
                    pedido.requestedScopes = [.fullName, .email]
                } onCompletion: { resultado in
                    if let dado = SessaoApple.partilhada.concluir(resultado) { nome = dado }
                    if case .success = resultado { ir(para: .ritmo) }
                }
                .signInWithAppleButtonStyle(esquema == .dark ? .white : .black)
                .frame(height: 52)
                .clipShape(RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
                .padding(.top, 8)
                alternativa(String(localized: "Saltar e explorar a app")) { concluir() }

            case .ritmo:
                BotaoLume(titulo: "Continuar") {
                    aplicarRitmo()
                    ir(para: .mes)
                }
                alternativa(String(localized: "Configurar mais tarde")) { concluir() }

            case .mes:
                BotaoLume(titulo: "Guardar e continuar") {
                    aplicarMes()
                    ir(para: .contasFixas)
                }
                alternativa(String(localized: "Saltar este passo")) { ir(para: .contasFixas) }

            case .contasFixas:
                BotaoLume(titulo: contasFixasEscolhidas.isEmpty ? "Continuar" : "Guardar e continuar") {
                    aplicarContasFixas()
                    ir(para: .notificacoes)
                }
                alternativa(String(localized: "Saltar este passo")) { ir(para: .notificacoes) }

            case .notificacoes:
                BotaoLume(titulo: "Ativar notificações") {
                    Task {
                        _ = try? await UNUserNotificationCenter.current()
                            .requestAuthorization(options: [.alert, .badge, .sound])
                        ir(para: .pronto)
                    }
                }
                alternativa(String(localized: "Agora não")) { ir(para: .pronto) }

            case .pronto:
                BotaoLume(titulo: "Entrar na minha Lume") { concluir() }
            }
        }
    }

    private func alternativa(_ titulo: String, acao: @escaping () -> Void) -> some View {
        BotaoLume(titulo: titulo, estilo: .texto, acao: acao)
            .frame(maxWidth: .infinity)
    }

    private func campo(_ legenda: String, @ViewBuilder conteudo: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Legenda(legenda)
            conteudo()
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .background(Tema.superficie, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
                .overlay(
                    RoundedRectangle(cornerRadius: Tema.Raio.campo)
                        .strokeBorder(Tema.separador, lineWidth: 1)
                )
        }
    }

    /// O texto de exemplo dos campos, em cinzento legível (≥3,5:1).
    private func exemplo(_ texto: String) -> Text {
        Text(texto).foregroundStyle(Tema.placeholder)
    }

    /// Ícone 3D da Lume (os renders "Ilustracao3D-…"), para coisas.
    private func icone3D(_ tipo: Ilustracao.Tipo, lado: CGFloat) -> some View {
        Image(tipo.imagem)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: lado, height: lado)
            .accessibilityHidden(true)
    }

    /// Cartão de destaque (o único olive da app) com um ícone 3D ou de linha.
    private func cartaoDeDestaque(
        ilustracao: Ilustracao.Tipo? = nil,
        simbolo: String? = nil,
        titulo: String,
        texto: String
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            if let ilustracao {
                icone3D(ilustracao, lado: 48)
            } else if let simbolo {
                Image(systemName: simbolo)
                    .font(.system(size: 20, weight: .medium))
                    .textoDourado()
                    .frame(width: 48, height: 48)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(titulo)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(texto)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .cartaoCafe()
    }

    private func nota(_ texto: String, cor: Color = Tema.tintaSuave) -> some View {
        Text(texto)
            .font(Tema.fonte(12))
            .foregroundStyle(cor)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    // MARK: - 01 Boas-vindas

    /// Hierarquia: logo grande → legenda "Boas-vindas à Lume" → o tagline
    /// como título. A marca aparece uma vez só.
    @ViewBuilder
    private var boasVindas: some View {
        VStack(spacing: 12) {
            Image("SimboloLume")
                .resizable()
                .scaledToFit()
                .frame(width: 132, height: 132)
                .shadow(color: Tema.dourado.opacity(marcaVisivel ? 0.3 : 0), radius: 22, y: 10)
                .padding(.bottom, 12)
                .accessibilityHidden(true)
                // O logo sai do desfoque e assenta com um ressalto leve.
                .scaleEffect(marcaVisivel ? 1 : 0.82)
                .blur(radius: marcaVisivel ? 0 : 14)
                .opacity(marcaVisivel ? 1 : 0)
                .animation(.spring(duration: 0.9, bounce: 0.22), value: marcaVisivel)
                .entrada(0)

            Group {
                Legenda(legendaDoPasso.0)

                Text("Menos contas na cabeça.\nMais espaço para viver.")
                    .font(Tema.fonte(28, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            // A frase escreve-se letra a letra, logo a seguir ao logo.
            .textRenderer(RevelacaoDeTexto(progresso: marcaVisivel ? 1 : 0))
            .animation(.smooth(duration: 1.1).delay(0.25), value: marcaVisivel)
            .entrada(1)
        }
        .frame(maxWidth: .infinity)
        .task {
            guard !marcaVisivel else { return }
            if reduzirMovimento { marcaVisivel = true; return }
            // Espera que a folha acabe de subir, para se ver a entrada.
            try? await Task.sleep(for: .seconds(0.35))
            marcaVisivel = true
        }

        // As três promessas chegam juntas, quando a frase acaba.
        VStack(alignment: .leading, spacing: 16) {
            vantagem(.balao, String(localized: "Escreve como falas"), String(localized: "Ou fala, ou fotografa um talão."))
                .entrada(2)
            vantagem(.cartoes, String(localized: "Percebe para onde vai"), String(localized: "Movimentos, contas e limites num só lugar."))
                .entrada(3)
            vantagem(.cadeado, String(localized: "O teu espaço, privado"), String(localized: "Podes começar sem criar conta."))
                .entrada(4)
        }
        .padding(.top, 16)
        .opacity(marcaVisivel ? 1 : 0)
        .blur(radius: marcaVisivel ? 0 : 8)
        .offset(y: marcaVisivel ? 0 : 12)
        .animation(.smooth(duration: 0.7).delay(0.75), value: marcaVisivel)
    }

    private func vantagem(_ ilustracao: Ilustracao.Tipo, _ titulo: String, _ texto: String) -> some View {
        HStack(spacing: 14) {
            icone3D(ilustracao, lado: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(texto)
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - 05 Passo 1 · Ao teu ritmo

    @ViewBuilder
    private var ritmo: some View {
        Text("Vamos pôr tudo ao teu gosto.")
            .font(Tema.fonte(15))
            .foregroundStyle(Tema.tintaSuave)

        campo(String(localized: "Como te podemos chamar?")) {
            TextField("Nome", text: $nome, prompt: exemplo(String(localized: "O teu nome")))
                .textContentType(.givenName)
        }
        // A moeda vem da região do iPhone; não é um campo para escrever,
        // por isso diz onde se muda em vez de parecer editável.
        campo(String(localized: "Moeda principal")) {
            HStack {
                Text(verbatim: "\(Moeda.nome(Moeda.atual)) · \(Moeda.atual)")
                    .foregroundStyle(Tema.tinta)
                Spacer(minLength: 8)
                Text("Muda no Perfil")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        campo(String(localized: "Nome da primeira conta")) {
            TextField("Nome da conta", text: $nomeDaConta, prompt: exemplo(String(localized: "Conta principal")))
        }
        campo(String(localized: "Quanto tens nesta conta hoje?")) {
            TextField("Saldo atual", value: $saldo, format: .euros, prompt: exemplo(FormatadorDeMoeda.texto(0)))
                .keyboardType(.decimalPad)
                .monospacedDigit()
        }

        cartaoDeDestaque(
            ilustracao: .cartoes,
            titulo: String(localized: "Começa com o que já sabes."),
            texto: String(localized: "Organiza os teus registos, sem ligar o banco.")
        )
    }

    private func aplicarRitmo() {
        let limpo = nome.trimmingCharacters(in: .whitespaces)
        if !limpo.isEmpty { nomeDePerfil = limpo }
        let nomeConta = nomeDaConta.trimmingCharacters(in: .whitespaces)
        guard !nomeConta.isEmpty else { return }
        if let contaCriada {
            contaCriada.nome = nomeConta
            contaCriada.saldoInicial = saldo
        } else if contas.isEmpty {
            // Quem já tem contas (vindas do iCloud) não ganha uma repetida.
            let conta = Conta(nome: nomeConta, tipo: .aOrdem, saldoInicial: saldo)
            conta.principal = true
            contexto.insert(conta)
            contaCriada = conta
        }
        try? contexto.save()
    }

    // MARK: - 06 Passo 2 · O teu mês

    /// O que entra e o que se põe de parte: é daqui que sai o número de
    /// cada dia (`CalculadoraDoDia`), depois de tiradas as contas fixas.
    @ViewBuilder
    private var mes: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Quanto recebes por mês?")
                .font(Tema.fonte(17, .semibold))
                .foregroundStyle(Tema.tinta)
            Text("Salário, pensão, bolsa… o que entra, já líquido. Ajustas quando quiseres.")
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
                .fixedSize(horizontal: false, vertical: true)
        }

        VStack(alignment: .leading, spacing: 8) {
            Legenda("Rendimento mensal")
            CampoDeEurosEscrito(
                titulo: "Rendimento mensal",
                valor: Binding<Decimal?>(
                    get: { rendimento > .zero ? rendimento : nil },
                    set: { rendimento = $0 ?? .zero }
                ),
                prompt: exemplo(FormatadorDeMoeda.texto(1450))
            )
                .font(Tema.fonte(34, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
            Divider().overlay(Tema.dourado)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cartaoCafe()

        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Quanto queres pôr de parte?")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Para poupar. Pode ficar a zero.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            Spacer(minLength: 8)
            CampoDeEuros(valor: $poupanca)
        }
        .padding(16)
        .cartao()

        if rendimento > .zero {
            nota(String(localized: "Ficam \(FormatadorDeMoeda.texto(max(rendimento - poupanca, .zero))) para as despesas do mês."))
        }

        if !categorias.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Legenda("Começamos com")
                FluxoDeChips(nomes: categorias.map(\.nome.traduzido))
            }
        }
    }

    private func aplicarMes() {
        guard rendimento > .zero || poupanca > .zero else { return }
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        let mes = calendario.component(.month, from: .now)
        let atual = definicoes.first(where: { $0.ano == ano && $0.mes == mes }) ?? {
            let novas = DefinicoesDoMes(ano: ano, mes: mes)
            contexto.insert(novas)
            return novas
        }()
        if rendimento > .zero { atual.rendimentoEsperado = rendimento }
        atual.poupancaPlaneada = poupanca
        try? contexto.save()
    }

    // MARK: - 06b Passo 3 · Contas fixas

    /// As contas de todos os meses mais comuns, para marcar em vez de
    /// escrever. Cada uma escolhida pede só o valor e o dia.
    @ViewBuilder
    private var contasFixasSugeridas: some View {
        Text("Marca as que pagas todos os meses. A Lume reserva-as logo, para o número de cada dia bater certo.")
            .font(Tema.fonte(15))
            .foregroundStyle(Tema.tintaSuave)
            .fixedSize(horizontal: false, vertical: true)

        VStack(spacing: 0) {
            ForEach($contasFixas) { $conta in
                if conta.id != contasFixas.first?.id {
                    Divider().overlay(Tema.separador)
                }
                LinhaDeContaFixa(conta: $conta)
            }
        }
        .padding(.horizontal, 16)
        .cartao()

        if !contasFixasEscolhidas.isEmpty {
            let total = contasFixasEscolhidas.reduce(Decimal.zero) { $0 + $1.valor }
            let livre = rendimento - poupanca - total
            nota(rendimento > .zero
                 ? String(localized: "\(FormatadorDeMoeda.texto(total)) por mês em contas fixas. Ficam \(FormatadorDeMoeda.texto(max(livre, .zero))) para o dia a dia.")
                 : String(localized: "\(FormatadorDeMoeda.texto(total)) por mês em contas fixas."))
        }

        nota(String(localized: "Outras acrescentas no Perfil → Contas fixas. A Lume também as sugere quando as vê a repetir."))
    }

    private var contasFixasEscolhidas: [ContaFixaSugerida] {
        contasFixas.filter { $0.escolhida && $0.valor > .zero }
    }

    private func aplicarContasFixas() {
        let existentes = Set(recorrentes.map { ImportadorDeExtratos.normalizar($0.nome) })
        for conta in contasFixasEscolhidas {
            guard !existentes.contains(ImportadorDeExtratos.normalizar(conta.nome)) else { continue }
            contexto.insert(Recorrente(
                nome: conta.nome,
                valor: conta.valor,
                diaDoMes: conta.dia,
                categoria: categorias.first { $0.nome == conta.categoria },
                eSubscricao: conta.eSubscricao
            ))
        }
        try? contexto.save()
    }

    // MARK: - 07 Passo 4 · Notificações

    @ViewBuilder
    private var notificacoes: some View {
        cartaoDeDestaque(
            simbolo: "bell",
            titulo: String(localized: "Um lembrete na altura certa."),
            texto: String(localized: "Dois avisos, nada mais.")
        )

        VStack(alignment: .leading, spacing: 0) {
            linhaDeNotificacao(String(localized: "Quanto podes gastar hoje"), String(localized: "Todas as manhãs, às 8h."))
            Divider().overlay(Tema.separador)
            linhaDeNotificacao(String(localized: "Contas fixas"), String(localized: "Na véspera de cada conta."))
        }
        .padding(.horizontal, 18)
        .cartao()

        nota(String(localized: "Podes alterar esta escolha no Perfil."))
    }

    private func linhaDeNotificacao(_ titulo: String, _ texto: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(Tema.fonte(15, .semibold))
                .foregroundStyle(Tema.tinta)
            Text(texto)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: - 08 Tudo pronto

    /// Como as boas-vindas: logo → legenda → título, e o resumo por baixo.
    @ViewBuilder
    private var pronto: some View {
        VStack(spacing: 12) {
            Image("SimboloLume")
                .resizable()
                .scaledToFit()
                .frame(width: 112, height: 112)
                .shadow(color: Tema.dourado.opacity(0.3), radius: 22, y: 10)
                .padding(.bottom, 8)
                .accessibilityHidden(true)
                // Assenta com um ressalto, como um selo.
                .scaleEffect(prontoVisivel ? 1 : 0.7)
                .rotationEffect(.degrees(prontoVisivel ? 0 : -12))
                .animation(.spring(duration: 0.8, bounce: 0.35), value: prontoVisivel)
                .entrada(0)

            Legenda(legendaDoPasso.0)

            Text(legendaDoPasso.1)
                .font(Tema.fonte(28, .semibold))
                .foregroundStyle(Tema.tinta)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .textRenderer(RevelacaoDeTexto(progresso: prontoVisivel ? 1 : 0))
                .animation(.smooth(duration: 0.9).delay(0.2), value: prontoVisivel)

            Text("O primeiro passo já está dado.")
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tintaSuave)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .onAppear { mostrarPronto() }
        .sensoryFeedback(.success, trigger: prontoVisivel) { _, novo in novo }

        VStack(spacing: 0) {
            linhaDeResumo(String(localized: "Moeda"), "\(Moeda.nome(Moeda.atual)) · \(Moeda.atual)")
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Conta"), contas.first(where: \.principal).map { "\($0.nome) · \(FormatadorDeMoeda.texto($0.saldoAtual))" } ?? nomeDaConta)
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Rendimento mensal"), rendimento > .zero ? FormatadorDeMoeda.texto(rendimento) : String(localized: "Por definir"))
            Divider().overlay(Tema.separador)
            linhaDeResumo(
                String(localized: "Contas fixas"),
                contasFixasEscolhidas.isEmpty
                    ? String(localized: "Nenhuma")
                    : "\(contasFixasEscolhidas.count) · \(FormatadorDeMoeda.texto(contasFixasEscolhidas.reduce(Decimal.zero) { $0 + $1.valor }))"
            )
        }
        .padding(.horizontal, 18)
        .cartao()
        .padding(.top, 8)
        .entrada(2)

        HStack(spacing: 14) {
            icone3D(.balao, lado: 48)
            VStack(alignment: .leading, spacing: 3) {
                Legenda("Experimenta dizer")
                Text("“Gastei 3,40 € no café.”")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("A Lume ajuda-te a organizar o resto.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .cartaoCafe()
        .accessibilityElement(children: .combine)
        .entrada(3)

        // O que mais poupa trabalho e o que mais rende: oferecidos já, mas
        // sem obrigar.
        VStack(spacing: 0) {
            linhaDeExtra(.carteira, String(localized: "Pagas com Apple Pay?"), String(localized: "A Lume pode registar sozinha. Configura em 2 minutos.")) {
                abrirGuiaDoApplePay = true
            }
            Divider().overlay(Tema.separador).padding(.leading, 74)
            linhaDeExtra(.lupa, String(localized: "A que apoios tens direito?"), String(localized: "Umas perguntas rápidas e a Lume mostra-te abonos, descontos e prazos teus.")) {
                concluir()
                if let destino = URL(string: "lume://descobrir") { openURL(destino) }
            }
        }
        .cartao()
        .entrada(4)
        .sheet(isPresented: $abrirGuiaDoApplePay) { GuiaDoApplePayFolha() }
    }

    private func mostrarPronto() {
        if reduzirMovimento { prontoVisivel = true; return }
        prontoVisivel = false
        Task {
            try? await Task.sleep(for: .seconds(0.12))
            prontoVisivel = true
        }
    }

    private func linhaDeExtra(_ ilustracao: Ilustracao.Tipo, _ titulo: String, _ texto: String, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            HStack(spacing: 14) {
                icone3D(ilustracao, lado: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo)
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text(texto)
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.tintaSuave)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(EscalaAoTocar())
    }

    private func linhaDeResumo(_ titulo: String, _ valor: String) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tintaSuave)
            Spacer()
            Text(valor)
                .font(Tema.fonte(14, .medium))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    /// Entra na app com o que estiver preenchido, venha de onde vier
    /// (fim, "Saltar" ou "Configurar mais tarde").
    private func concluir() {
        aplicarRitmo()
        aoComecar()
    }
}

/// Uma conta fixa comum, por marcar, no passo "Contas fixas".
struct ContaFixaSugerida: Identifiable {
    let id: String
    let nome: String
    let simbolo: String
    /// O nome da categoria inicial onde fica arrumada.
    let categoria: String
    var eSubscricao = false
    var dia: Int
    var escolhida = false
    var valor = Decimal.zero

    static let comuns: [ContaFixaSugerida] = [
        .init(id: "renda", nome: String(localized: "Renda ou prestação da casa"), simbolo: "house", categoria: "Casa", dia: 1),
        .init(id: "luz", nome: String(localized: "Eletricidade e gás"), simbolo: "bolt", categoria: "Casa", dia: 10),
        .init(id: "agua", nome: String(localized: "Água"), simbolo: "drop", categoria: "Casa", dia: 15),
        .init(id: "net", nome: String(localized: "Internet e telemóvel"), simbolo: "wifi", categoria: "Casa", dia: 5),
        .init(id: "passe", nome: String(localized: "Passe de transportes"), simbolo: "tram", categoria: "Transportes", dia: 1),
        .init(id: "ginasio", nome: String(localized: "Ginásio"), simbolo: "figure.run", categoria: "Saúde", eSubscricao: true, dia: 1),
        .init(id: "streaming", nome: String(localized: "Streaming e música"), simbolo: "play.rectangle", categoria: "Subscrições", eSubscricao: true, dia: 15),
    ]
}

/// Uma linha do passo "Contas fixas": toca para marcar; marcada, pede o
/// valor e o dia em que sai.
private struct LinhaDeContaFixa: View {
    @Binding var conta: ContaFixaSugerida

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { conta.escolhida.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: conta.simbolo)
                        .font(.system(size: 16, weight: .medium))
                        .textoDourado()
                        .frame(width: 28)
                        .accessibilityHidden(true)
                    Text(conta.nome)
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                    Spacer(minLength: 8)
                    Image(systemName: conta.escolhida ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20))
                        .foregroundStyle(conta.escolhida ? Tema.ouro : AnyShapeStyle(Tema.separador))
                        .contentTransition(.symbolEffect(.replace))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(conta.escolhida ? .isSelected : [])

            if conta.escolhida {
                HStack(spacing: 10) {
                    CampoDeEuros(valor: $conta.valor)
                    Spacer(minLength: 8)
                    Picker("Dia do mês", selection: $conta.dia) {
                        ForEach(1...31, id: \.self) { dia in
                            Text("Dia \(dia)").tag(dia)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(Tema.tinta)
                }
                .padding(.leading, 40)
                .padding(.bottom, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

/// Chips de texto que quebram linha, para a lista "Começamos com".
private struct FluxoDeChips: View {
    let nomes: [String]

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(nomes, id: \.self) { nome in
                Text(nome)
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tinta)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Tema.bege, in: Capsule())
            }
        }
    }
}

/// Layout simples de fluxo: encosta os elementos à esquerda e quebra linha.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let largura = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, alturaDaLinha: CGFloat = 0
        for subview in subviews {
            let tamanho = subview.sizeThatFits(.unspecified)
            if x + tamanho.width > largura, x > 0 {
                x = 0
                y += alturaDaLinha + spacing
                alturaDaLinha = 0
            }
            x += tamanho.width + spacing
            alturaDaLinha = max(alturaDaLinha, tamanho.height)
        }
        return CGSize(width: largura, height: y + alturaDaLinha)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, alturaDaLinha: CGFloat = 0
        for subview in subviews {
            let tamanho = subview.sizeThatFits(.unspecified)
            if x + tamanho.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += alturaDaLinha + spacing
                alturaDaLinha = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += tamanho.width + spacing
            alturaDaLinha = max(alturaDaLinha, tamanho.height)
        }
    }
}

#Preview {
    BoasVindasView(aoComecar: {})
        .modelContainer(ContentorDeDados.emMemoria())
}

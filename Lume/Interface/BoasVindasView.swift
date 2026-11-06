import AuthenticationServices
import SwiftUI
import SwiftData
import UserNotifications

/// Os primeiros passos: boas-vindas e uma configuração curta em três
/// passos. Não há contas da Lume: "Continuar com a Apple" é opcional e só
/// traz o nome (`SessaoApple`); o resto fica no iPhone e no iCloud.
///
/// Regras de todos os passos: conteúdo em cima (ou centrado, nos ecrãs de
/// marca), a ação principal ancorada em baixo com as secundárias em texto
/// por baixo, e voltar a partir do segundo ecrã.
struct BoasVindasView: View {
    private enum Passo {
        case boasVindas
        case ritmo, limite, notificacoes, pronto
    }

    @Environment(\.modelContext) private var contexto
    @Query private var contas: [Conta]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var definicoes: [DefinicoesDoMes]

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
    @State private var orcamento = Decimal.zero
    @State private var abrirGuiaDoApplePay = false

    var body: some View {
        VStack(spacing: 0) {
            // No fim, o voltar fica no topo (o conteúdo está centrado).
            if passo == .pronto {
                HStack {
                    BotaoRedondo(simbolo: "chevron.left", rotulo: "Voltar", acao: voltar)
                    Spacer()
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 4)
            }

            GeometryReader { geometria in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if passo != .boasVindas && passo != .pronto {
                            cabecalho
                        }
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
                    .id(passo)
                    .transition(.asymmetric(
                        insertion: .move(edge: aAvancar ? .trailing : .leading).combined(with: .opacity),
                        removal: .opacity
                    ))
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollDismissesKeyboard(.interactively)
            }

            rodape
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 8)
                .padding(.bottom, 8)
        }
        .background(Tema.fundo)
    }

    private var ecraDeMarca: Bool { passo == .boasVindas || passo == .pronto }

    @ViewBuilder
    private var conteudo: some View {
        switch passo {
        case .boasVindas: boasVindas
        case .ritmo: ritmo
        case .limite: limite
        case .notificacoes: notificacoes
        case .pronto: pronto
        }
    }

    // MARK: - Navegação

    private func ir(para destino: Passo) {
        aAvancar = true
        withAnimation(.snappy(duration: 0.3)) {
            historico.append(passo)
            passo = destino
        }
    }

    private func voltar() {
        aAvancar = false
        withAnimation(.snappy(duration: 0.3)) {
            passo = historico.popLast() ?? .boasVindas
        }
    }

    // MARK: - Peças comuns

    private var legendaDoPasso: (String, String) {
        switch passo {
        case .boasVindas: (String(localized: "Boas-vindas à Lume"), String(localized: "Menos contas na cabeça. Mais espaço para viver."))
        case .ritmo: (String(localized: "Passo 1 de 3"), String(localized: "Ao teu ritmo"))
        case .limite: (String(localized: "Passo 2 de 3"), String(localized: "Um limite confortável"))
        case .notificacoes: (String(localized: "Passo 3 de 3"), String(localized: "Só o que importa"))
        case .pronto: (String(localized: "O teu espaço está pronto"), String(localized: "Tudo pronto, \(nomeParaSaudacao)"))
        }
    }

    private var nomeParaSaudacao: String {
        let limpo = nome.trimmingCharacters(in: .whitespaces)
        if !limpo.isEmpty { return limpo }
        return nomeDePerfil == "O teu nome" ? String(localized: "estás em casa") : nomeDePerfil
    }

    private var cabecalho: some View {
        VStack(alignment: .leading, spacing: 14) {
            CabecalhoDeEcra(legenda: legendaDoPasso.0, titulo: legendaDoPasso.1, aoVoltar: voltar)
            if let indice = indiceDoPasso {
                // As três barrinhas de progresso dos passos.
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { posicao in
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

    private var indiceDoPasso: Int? {
        switch passo {
        case .ritmo: 0
        case .limite: 1
        case .notificacoes: 2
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

            case .ritmo:
                BotaoLume(titulo: "Continuar") {
                    aplicarRitmo()
                    ir(para: .limite)
                }
                alternativa(String(localized: "Configurar mais tarde")) { concluir() }

            case .limite:
                BotaoLume(titulo: "Guardar e continuar") {
                    aplicarLimite()
                    ir(para: .notificacoes)
                }
                alternativa(String(localized: "Saltar por agora")) { ir(para: .notificacoes) }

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
                .shadow(color: Tema.dourado.opacity(0.3), radius: 22, y: 10)
                .padding(.bottom, 12)
                .accessibilityHidden(true)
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
            .entrada(1)
        }
        .frame(maxWidth: .infinity)

        // As três promessas entram uma a uma, depois do título.
        VStack(alignment: .leading, spacing: 16) {
            vantagem(.balao, String(localized: "Escreve como falas"), String(localized: "Ou fala, ou fotografa um talão."))
                .entrada(2)
            vantagem(.cartoes, String(localized: "Percebe para onde vai"), String(localized: "Movimentos, contas e limites num só lugar."))
                .entrada(3)
            vantagem(.cadeado, String(localized: "O teu espaço, privado"), String(localized: "Podes começar sem criar conta."))
                .entrada(4)
        }
        .padding(.top, 16)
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
        if contas.isEmpty, !nomeConta.isEmpty {
            let conta = Conta(nome: nomeConta, tipo: .aOrdem, saldoInicial: .zero)
            conta.principal = true
            contexto.insert(conta)
            try? contexto.save()
        }
    }

    // MARK: - 06 Passo 2 · Um limite confortável

    @ViewBuilder
    private var limite: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Quanto queres gastar por mês?")
                .font(Tema.fonte(17, .semibold))
                .foregroundStyle(Tema.tinta)
            Text("Para as tuas despesas. Ajustas quando quiseres.")
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
        }

        VStack(alignment: .leading, spacing: 8) {
            Legenda("Orçamento mensal")
            TextField("Orçamento mensal", value: $orcamento, format: .euros, prompt: exemplo(FormatadorDeMoeda.texto(1450)))
                .keyboardType(.decimalPad)
                .font(Tema.fonte(34, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
            Divider().overlay(Tema.dourado)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cartaoCafe()

        if !categorias.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Legenda("Começamos com")
                FluxoDeChips(nomes: categorias.map(\.nome.traduzido))
            }
        }
    }

    private func aplicarLimite() {
        guard orcamento > .zero else { return }
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        let mes = calendario.component(.month, from: .now)
        if let atual = definicoes.first(where: { $0.ano == ano && $0.mes == mes }) {
            atual.rendimentoEsperado = orcamento
        } else {
            let novas = DefinicoesDoMes(ano: ano, mes: mes)
            novas.rendimentoEsperado = orcamento
            contexto.insert(novas)
        }
        try? contexto.save()
    }

    // MARK: - 07 Passo 3 · Notificações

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
                .entrada(0)

            Legenda(legendaDoPasso.0)

            Text(legendaDoPasso.1)
                .font(Tema.fonte(28, .semibold))
                .foregroundStyle(Tema.tinta)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text("O primeiro passo já está dado.")
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tintaSuave)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)

        VStack(spacing: 0) {
            linhaDeResumo(String(localized: "Moeda"), "\(Moeda.nome(Moeda.atual)) · \(Moeda.atual)")
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Conta"), contas.first(where: \.principal)?.nome ?? nomeDaConta)
            Divider().overlay(Tema.separador)
            linhaDeResumo(String(localized: "Orçamento mensal"), orcamento > .zero ? FormatadorDeMoeda.texto(orcamento) : String(localized: "Por definir"))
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

        // O que mais poupa trabalho: oferecido já, mas sem obrigar.
        Button { abrirGuiaDoApplePay = true } label: {
            HStack(spacing: 14) {
                icone3D(.carteira, lado: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pagas com Apple Pay?")
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("A Lume pode registar sozinha. Configura em 2 minutos.")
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
        .cartao()
        .entrada(4)
        .sheet(isPresented: $abrirGuiaDoApplePay) { GuiaDoApplePayFolha() }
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

    private func concluir() {
        aplicarRitmo()
        aoComecar()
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

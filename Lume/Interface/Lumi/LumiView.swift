import SwiftData
import SwiftUI

/// A Lumi: pergunta-se em linguagem normal e ela responde com os dados da
/// Lume, em cartões com números e ações. Só muda alguma coisa quando se
/// carrega em "Aplicar" ou "Já cancelei".
struct LumiView: View {
    /// Um pedido para fazer logo ao abrir (ex.: repartir a receita registada).
    var pedidoInicial: (intencao: IntencaoDaLumi, texto: String)?
    /// No separador da Lumi não há × para fechar; aberta por cima, há.
    var emSeparador = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var contexto
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    /// Os Documentos têm separador próprio (posto pela RaizView).
    @Environment(\.abrirDocumentos) private var abrirDocumentos
    @State private var conversa = ConversaDaLumi.partilhada
    @State private var verDocumentos = false
    @State private var documentoAberto: DocumentoAberto?
    @State private var texto = ""
    @State private var gravador = GravadorDeVoz()
    @State private var ajustar: AjusteAberto?
    @State private var organizar = false
    @State private var aRenomear: UUID?
    @State private var nomeNovo = ""
    @State private var aApagar: UUID?
    @State private var verArquivadas = false
    @State private var verExplicacao = false
    /// A resposta que acabou de chegar e se está a escrever. As do
    /// histórico aparecem já inteiras.
    @State private var aEscrever: UUID?
    @FocusState private var campoFocado: Bool
    @Query private var definicoes: [DefinicoesDoMes]
    @AppStorage("nomeDePerfil") private var nomeDePerfil = ""

    private struct DocumentoAberto: Identifiable {
        let id: UUID
    }

    private struct AjusteAberto: Identifiable {
        let id = UUID()
        let mensagem: UUID
        let cartao: Int
        let valor: Decimal
        let partes: [RepartidorDeExtra.Parte]
    }

    var body: some View {
        VStack(spacing: 0) {
            fecharDaFolha
            if mostrarHistorico {
                listaDeConversas
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            } else {
            topo
            ScrollViewReader { leitor in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        if conversa.mensagens.isEmpty {
                            boasVindas
                        }
                        ForEach(conversa.mensagens) { mensagem in
                            bolha(mensagem)
                                .id(mensagem.id)
                                .transition(transicao(de: mensagem.autor))
                        }
                        if conversa.aPensar {
                            APensar()
                                .id("a-pensar")
                                .transition(reduzirMovimento ? .opacity : .opacity.combined(with: .scale(scale: 0.9, anchor: .bottomLeading)))
                        }
                        Color.clear.frame(height: 8).id("fim")
                    }
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.top, 12)
                }
                .scrollDismissesKeyboard(.interactively)
                // Vazia, começa em cima (a Lumi à vista); com conversa, no fim.
                .defaultScrollAnchor(conversa.mensagens.isEmpty ? .top : .bottom)
                .onChange(of: conversa.mensagens.count) { antes, depois in
                    if depois > antes, let ultima = conversa.mensagens.last, ultima.autor == .lumi {
                        aEscrever = ultima.id
                    }
                    withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) { leitor.scrollTo("fim", anchor: .bottom) }
                }
                .onChange(of: conversa.aPensar) {
                    withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) { leitor.scrollTo("fim", anchor: .bottom) }
                }
                .onAppear { if !conversa.mensagens.isEmpty { leitor.scrollTo("fim", anchor: .bottom) } }
                // Os cartões chegam depois do texto: o fim desce com eles.
                .onChange(of: aEscrever) {
                    withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) { leitor.scrollTo("fim", anchor: .bottom) }
                }
            }
            barraDeEscrita
            }
        }
        .background(Tema.fundo.ignoresSafeArea())
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: mostrarHistorico)
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: conversa.atual)
        .alert("Mudar o nome", isPresented: Binding(get: { aRenomear != nil }, set: { if !$0 { aRenomear = nil } })) {
            TextField("Nome", text: $nomeNovo)
            Button("Cancelar", role: .cancel) {}
            Button("Guardar") { if let aRenomear { conversa.renomear(aRenomear, para: nomeNovo) } }
        }
        .confirmationDialog("Apagar esta conversa?", isPresented: Binding(get: { aApagar != nil }, set: { if !$0 { aApagar = nil } }), titleVisibility: .visible) {
            Button("Apagar", role: .destructive) { if let aApagar { withAnimation { conversa.apagar(aApagar) } } }
        } message: {
            Text("A conversa só existe neste iPhone. Os teus dados na Lume não mudam.")
        }
        // Cada mensagem entra com mola curta; a resposta da Lumi chega
        // logo a seguir ao "a pensar" sair, sem saltos.
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento) ?? .linear(duration: 0.15), value: conversa.mensagens)
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento) ?? .linear(duration: 0.15), value: conversa.aPensar)
        .sensoryFeedback(.impact(weight: .light), trigger: conversa.mensagens.count) { antes, depois in depois > antes }
        .task {
            conversa.ligar(contexto)
            await LojaDaLume.partilhada.comecar()
            if let pedidoInicial {
                await conversa.pedir(pedidoInicial.intencao, comoTexto: pedidoInicial.texto)
            }
            #if DEBUG
            if CommandLine.arguments.contains("-lumiOrganizar") { organizar = true }
            // Para as capturas: -lumiPedidos "Onde gasto mais?|recebi 10 €"
            if let i = CommandLine.arguments.firstIndex(of: "-lumiPedidos"), CommandLine.arguments.indices.contains(i + 1) {
                conversa.novaConversa()
                for pedido in CommandLine.arguments[i + 1].split(separator: "|") {
                    await conversa.enviar(String(pedido))
                }
            }
            #endif
        }
        .onChange(of: gravador.transcricao) {
            if gravador.aGravar { texto = gravador.transcricao }
        }
        .onChange(of: gravador.aGravar) { antes, agora in
            guard antes, !agora else { return }
            enviar()
        }
        // Só quando não há separador dos Documentos (pré-visualizações).
        .sheet(isPresented: $verDocumentos) {
            NavigationStack { DocumentosView(aoFechar: { verDocumentos = false }) }
        }
        .sheet(item: $documentoAberto) { DocumentoPorID(id: $0.id) }
        .sheet(item: $ajustar) { aberto in
            AjustarReparticaoView(valor: aberto.valor, partes: aberto.partes) { novas in
                conversa.substituirPartes(mensagem: aberto.mensagem, cartao: aberto.cartao, partes: novas)
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $organizar) {
            DividirRendimentoView(valor: rendimentoDoMes)
        }
        .sheet(isPresented: $verExplicacao) {
            FolhaDeExplicacao(titulo: "Lumi", pontos: Self.explicacao)
        }
    }

    private var rendimentoDoMes: Decimal {
        let agora = Calendar.current.dateComponents([.year, .month], from: .now)
        return definicoes.first { $0.ano == agora.year && $0.mes == agora.month }?.rendimentoEsperado ?? .zero
    }

    // MARK: - Topo

    /// Ao abrir a app vê-se primeiro o histórico; um pedido vindo de fora
    /// (ex.: repartir a receita) vai direto à conversa.
    private var mostrarHistorico: Bool { conversa.aVerHistorico && pedidoInicial == nil }

    private var topo: some View {
        HStack(alignment: .center, spacing: 8) {
            BotaoRedondo(simbolo: "list.bullet", rotulo: "Conversas") { conversa.verHistorico() }
            VStack(alignment: .leading, spacing: 3) {
                Legenda("Lumi")
                Text(conversa.conversaAtual?.tituloVisivel ?? String(localized: "Nova conversa"))
                    .font(Tema.fonte(19, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.leading, 4)
            Spacer(minLength: 4)
            BotaoRedondo(simbolo: "square.and.pencil", rotulo: "Nova conversa") { conversa.novaConversa() }
                .disabled(conversa.mensagens.isEmpty)
            Menu {
                if let atual = conversa.conversaAtual {
                    Button("Mudar o nome", systemImage: "pencil") { pedirNome(atual) }
                    Button("Arquivar", systemImage: "archivebox") {
                        conversa.arquivar(atual.id)
                        conversa.verHistorico()
                    }
                }
                Button("Banco de documentos", systemImage: "doc.text.magnifyingglass", action: verOsDocumentos)
                Button("Como funciona", systemImage: "info.circle") { verExplicacao = true }
                if let atual = conversa.conversaAtual {
                    Button("Apagar conversa", systemImage: "trash", role: .destructive) { aApagar = atual.id }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.tinta)
                    .frame(width: BotaoRedondo.tamanho, height: BotaoRedondo.tamanho)
                    .background(Tema.bege, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .padding(-2)
            }
            .accessibilityLabel("Mais opções")
        }
        .padding(.horizontal, Tema.margemDoEcra)
        // Mais folga em cima e em baixo: a primeira mensagem não pode
        // encostar aos botões.
        .padding(.top, emSeparador ? 14 : 4)
        .padding(.bottom, 14)
        .background(Tema.fundo)
        .overlay(alignment: .bottom) { Divider().overlay(Tema.separador) }
    }

    // MARK: - Histórico

    private func pedirNome(_ c: ConversaGuardada) {
        nomeNovo = c.tituloVisivel
        aRenomear = c.id
    }

    private var listaDeConversas: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        Legenda("Lumi")
                        Text("Conversas")
                            .font(Tema.fonte(27, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer()
                    BotaoDeExplicacao(titulo: "Lumi", pontos: Self.explicacao)
                }
                .padding(.top, emSeparador ? 8 : 0)

                cartaoDoMes

                BotaoLume(titulo: String(localized: "Nova conversa"), simbolo: "square.and.pencil") { conversa.novaConversa() }

                if !conversa.arquivo.ativas.isEmpty {
                    linhas(conversa.arquivo.ativas, arquivadas: false)
                }

                if !conversa.arquivo.arquivadas.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            withAnimation(Tema.Movimento.mola) { verArquivadas.toggle() }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "archivebox")
                                Text("Arquivadas (\(conversa.arquivo.arquivadas.count))")
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .rotationEffect(.degrees(verArquivadas ? 0 : -90))
                            }
                            .font(Tema.fonte(15, .medium))
                            .foregroundStyle(Tema.tintaSuave)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if verArquivadas {
                            linhas(conversa.arquivo.arquivadas, arquivadas: true)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
    }

    /// O mês num relance, com números reais, e três perguntas que abrem
    /// logo uma conversa nova. Sem gastos ainda, só as perguntas.
    private var cartaoDoMes: some View {
        let relance = conversa.relance()
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                PersonagemDaLumi(lado: 44)
                VStack(alignment: .leading, spacing: 4) {
                    if let relance {
                        Text("Este mês já gastaste \(FormatadorDeMoeda.texto(relance.total)).")
                            .font(Tema.fonte(16, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                        if let nome = relance.maiorCategoria, let valor = relance.valorDaMaior {
                            Text("Onde vai mais: \(nome.traduzido), \(FormatadorDeMoeda.texto(valor)).")
                                .font(Tema.fonte(14))
                                .foregroundStyle(Tema.tintaSuave)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let poupanca = relance.poupancaPorAno, poupanca > .zero {
                            Text("Vi como poupar até \(FormatadorDeMoeda.texto(poupanca)) por ano.")
                                .font(Tema.fonte(14, .medium))
                                .foregroundStyle(Tema.ouro)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text("Pergunta-me o que quiseres sobre o teu dinheiro.")
                            .font(Tema.fonte(16, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Com os teus dados. Nada muda sem confirmares.")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            VStack(spacing: 0) {
                let perguntas = Array(MotorDaLumi.sugestoesIniciais.prefix(3))
                ForEach(Array(perguntas.enumerated()), id: \.offset) { i, pergunta in
                    Button {
                        conversa.novaConversa()
                        enviar(pergunta)
                    } label: {
                        HStack {
                            Text(pergunta)
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if i < perguntas.count - 1 { Divider().overlay(Tema.separador) }
                }
            }
        }
        .padding(16)
        .cartao()
    }

    private func linhas(_ lista: [ConversaGuardada], arquivadas: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(lista.enumerated()), id: \.element.id) { i, c in
                HStack(spacing: 12) {
                    Button { conversa.abrir(c.id) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(c.tituloVisivel)
                                    .font(Tema.fonte(15, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text(c.atualizadaEm, format: .relative(presentation: .named, unitsStyle: .abbreviated))
                                    .font(Tema.fonte(12))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .lineLimit(1)
                            }
                            Text(c.ultimaFala)
                                .font(Tema.fonte(13))
                                .foregroundStyle(Tema.tintaSuave)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Menu {
                        menuDaConversa(c, arquivada: arquivadas)
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Tema.tintaSuave)
                            .frame(width: 36, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Opções da conversa")
                }
                .contextMenu { menuDaConversa(c, arquivada: arquivadas) }
                if i < lista.count - 1 { Divider().overlay(Tema.separador) }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .cartao()
    }

    @ViewBuilder
    private func menuDaConversa(_ c: ConversaGuardada, arquivada: Bool) -> some View {
        Button("Mudar o nome", systemImage: "pencil") { pedirNome(c) }
        if arquivada {
            Button("Tirar do arquivo", systemImage: "tray.and.arrow.up") { withAnimation(Tema.Movimento.mola) { conversa.arquivar(c.id, false) } }
        } else {
            Button("Arquivar", systemImage: "archivebox") { withAnimation(Tema.Movimento.mola) { conversa.arquivar(c.id) } }
        }
        Button("Apagar", systemImage: "trash", role: .destructive) { aApagar = c.id }
    }

    /// Aberta por cima (folha), o × segue a regra das folhas: à esquerda,
    /// numa linha própria, concêntrico com o canto.
    @ViewBuilder
    private var fecharDaFolha: some View {
        if !emSeparador {
            HStack {
                BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
                Spacer()
            }
            // As mesmas medidas do `CabecalhoDeEcra` com `aoVoltar`.
            .padding(.horizontal, Tema.topoDaFolha - Tema.margemDoEcra)
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 4)
        }
    }

    /// Vai ao separador dos Documentos; aberta numa folha, fecha-a primeiro.
    private func verOsDocumentos() {
        guard let abrirDocumentos else { verDocumentos = true; return }
        if !emSeparador { dismiss() }
        abrirDocumentos(false)
    }

    // MARK: - Como funciona

    /// O que antes estava escrito por extenso no início da conversa.
    static let explicacao: [PontoDeExplicacao] = [
        PontoDeExplicacao("text.bubble", "Pergunta como falas", "Sobre o teu dinheiro, ou pede-me um documento."),
        PontoDeExplicacao("chart.bar.xaxis", "Com os teus dados", "Respondo com o que está na Lume, em cartões com números e ações."),
        PontoDeExplicacao("checkmark.seal", "Nada muda sem ti", "Só mudo alguma coisa quando carregas em «Aplicar» ou «Já cancelei»."),
        PontoDeExplicacao("iphone", "Conversas no iPhone", "As conversas só existem neste iPhone. Podes mudar-lhes o nome, arquivá-las ou apagá-las no menu."),
    ]

    // MARK: - Início da conversa

    private var saudacao: String {
        let nome = nomeDePerfil.trimmingCharacters(in: .whitespaces)
        guard !nome.isEmpty, nome != DefinicoesView.nomePorOmissao else { return String(localized: "Olá, sou a Lumi") }
        let primeiro = nome.split(separator: " ").first.map(String.init) ?? nome
        return String(localized: "Olá, \(primeiro)")
    }

    private var boasVindas: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(spacing: 10) {
                // Ao centro e viva: toca-se nela e responde. Enquanto se
                // escreve, o brilho corre mais depressa (está atenta).
                SeloInterativo(
                    estado: campoFocado || !texto.isEmpty ? .atento : .repouso,
                    lado: 112,
                    frase: { conversa.fraseRapida() },
                    comCara: true
                )
                Text(saudacao)
                    .font(Tema.fonte(30, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Pergunta-me sobre o teu dinheiro ou pede um documento.")
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tintaSuave)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)

            VStack(spacing: 10) {
                let simbolos = ["chart.bar.xaxis", "leaf", "repeat", "square.grid.2x2", "doc.text.magnifyingglass"]
                ForEach(Array(MotorDaLumi.sugestoesIniciais.enumerated()), id: \.offset) { i, sugestao in
                    Button {
                        enviar(sugestao)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: simbolos[i % simbolos.count])
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Tema.castanho)
                                .frame(width: 38, height: 38)
                                .background(Tema.cafe, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Text(sugestao)
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .cartao(raio: 20)
                    }
                    .buttonStyle(EscalaAoTocar())
                }
            }
        }
    }

    // MARK: - Mensagens

    /// As mensagens entram do lado de quem fala: as tuas sobem da direita
    /// (de onde vem o compositor), as da Lumi abrem da esquerda.
    private func transicao(de autor: MensagemDaLumi.Autor) -> AnyTransition {
        guard !reduzirMovimento else { return .opacity }
        let ancora: UnitPoint = autor == .pessoa ? .bottomTrailing : .topLeading
        return .asymmetric(
            insertion: .opacity
                .combined(with: .scale(scale: 0.94, anchor: ancora))
                .combined(with: .offset(y: 10)),
            removal: .opacity
        )
    }

    @ViewBuilder
    private func bolha(_ mensagem: MensagemDaLumi) -> some View {
        switch mensagem.autor {
        case .pessoa:
            HStack {
                Spacer(minLength: 48)
                Text(mensagem.texto)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .textSelection(.enabled)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    // A "cauda" da bolha: o canto de baixo, do lado de quem
                    // fala, menos redondo — lê-se logo de quem é a mensagem.
                    .background(Tema.cafe, in: UnevenRoundedRectangle(
                        topLeadingRadius: 20, bottomLeadingRadius: 20,
                        bottomTrailingRadius: 6, topTrailingRadius: 20,
                        style: .continuous
                    ))
            }
        case .lumi:
            let ultima = mensagem.id == conversa.mensagens.last?.id
            RespostaDaLumi(
                texto: mensagem.texto,
                // Só a resposta mais recente ganha vida (ri-se quando
                // chega); as anteriores ficam quietas.
                viva: ultima && !conversa.aPensar,
                escrever: mensagem.id == aEscrever,
                aoAcabar: { if aEscrever == mensagem.id { aEscrever = nil } }
            ) {
                ForEach(Array(mensagem.cartoes.enumerated()), id: \.offset) { indice, cartao in
                    vista(cartao, mensagem: mensagem.id, indice: indice)
                }
                if ultima, !mensagem.sugestoes.isEmpty, !conversa.aPensar {
                    sugestoes(mensagem.sugestoes)
                        .transition(.opacity.combined(with: .offset(y: 6)))
                }
            }
        }
    }

    @ViewBuilder
    private func vista(_ cartao: CartaoDaLumi, mensagem: UUID, indice: Int) -> some View {
        switch cartao {
        case .gastos(let resumo):
            CartaoDeGastosDaLumi(resumo: resumo)
        case .poupancas(let sinais):
            CartaoDePoupancasDaLumi(sinais: sinais)
        case .subscricao(let veredicto, let estado):
            CartaoDeSubscricaoDaLumi(
                veredicto: veredicto, estado: estado,
                aoCancelar: { conversa.prepararCancelamento(mensagem: mensagem, cartao: indice) },
                aoManter: { conversa.manter(mensagem: mensagem, cartao: indice) }
            )
        case .cancelar(_, let nome, let porAno, let pagina, let texto, let estado):
            CartaoDeCancelarDaLumi(
                nome: nome, porAno: porAno, pagina: pagina, texto: texto, estado: estado,
                aoJaCancelar: { conversa.jaCancelei(mensagem: mensagem, cartao: indice) },
                aoManter: { conversa.manter(mensagem: mensagem, cartao: indice) }
            )
        case .repartir(let valor, let partes, _, _, let estado):
            CartaoDeRepartirDaLumi(
                valor: valor, partes: partes, estado: estado,
                aoAplicar: { conversa.aplicar(mensagem: mensagem, cartao: indice) },
                aoAjustar: { ajustar = AjusteAberto(mensagem: mensagem, cartao: indice, valor: valor, partes: partes) }
            )
            .sensoryFeedback(.success, trigger: estado == .feito)
        case .abrirQuestionario:
            BotaoLume(titulo: String(localized: "Organizar o mês"), simbolo: "square.grid.2x2") { organizar = true }
        case .documentos(let fichas):
            CartaoDeDocumentosDaLumi(fichas: fichas) { documentoAberto = DocumentoAberto(id: $0) }
        case .abrirDocumentos:
            BotaoLume(titulo: String(localized: "Abrir o banco de documentos"), simbolo: "doc.text.magnifyingglass", acao: verOsDocumentos)
        case .plus:
            BloqueioPlus(funcionalidade: .lumi)
        }
    }

    private func sugestoes(_ lista: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(lista, id: \.self) { sugestao in
                    Button { enviar(sugestao) } label: {
                        Text(sugestao)
                            .font(Tema.fonte(13, .medium))
                            .foregroundStyle(Tema.castanho)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(Tema.superficie, in: Capsule())
                            .overlay(Capsule().strokeBorder(Tema.separador))
                            .frame(minHeight: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(EscalaAoTocar())
                }
            }
        }
        .scrollClipDisabled()
    }

    // MARK: - Escrever

    /// O compositor: um só campo arredondado com o botão lá dentro, como
    /// nas apps de mensagens — microfone quando está vazio, seta para
    /// enviar quando há texto, parar enquanto ouve.
    private var barraDeEscrita: some View {
        let vazio = texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let simbolo = gravador.aGravar ? "stop.fill" : (vazio ? "mic.fill" : "arrow.up")
        return VStack(spacing: 6) {
            if let aviso = gravador.mensagem {
                Text(aviso)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .transition(.opacity)
            }
            HStack(alignment: .bottom, spacing: 4) {
                TextField("", text: $texto, prompt: Text(gravador.aGravar ? "A ouvir…" : "Pergunta à Lumi…").foregroundStyle(Tema.placeholder), axis: .vertical)
                    .font(Tema.fonte(16))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(1...5)
                    .focused($campoFocado)
                    .submitLabel(.send)
                    .onSubmit { enviar() }
                    .padding(.leading, 18)
                    .padding(.vertical, 13)
                    .accessibilityLabel("Pergunta à Lumi")

                Button {
                    if vazio || gravador.aGravar {
                        Task { await gravador.alternar() }
                    } else {
                        enviar()
                    }
                } label: {
                    // 36 pt à vista dentro de um campo de 48 pt: 6 pt de folga
                    // a toda a volta, concêntrico com o raio do campo.
                    Image(systemName: simbolo)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(vazio && !gravador.aGravar ? AnyShapeStyle(Tema.tintaFosca) : Tema.ouro)
                        .frame(width: 36, height: 36)
                        .background {
                            Circle().fill(vazio && !gravador.aGravar ? AnyShapeStyle(Color.clear) : Tema.douradoDaBarra)
                        }
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.pulse, isActive: gravador.aGravar && !reduzirMovimento)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(EscalaAoTocar())
                .padding(.trailing, 2)
                .padding(.bottom, 2)
                .disabled(conversa.aPensar)
                .opacity(conversa.aPensar ? 0.45 : 1)
                .accessibilityLabel(gravador.aGravar ? "Parar de ouvir" : (vazio ? "Falar" : "Enviar"))
            }
            .frame(minHeight: 48)
            .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                // O contorno acende com o foco (ou a ouvir), para se saber
                // onde está a escrita.
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(campoFocado || gravador.aGravar ? Tema.dourado.opacity(0.7) : Tema.separador, lineWidth: campoFocado || gravador.aGravar ? 1.2 : 1)
            }
            .sombraDeCartao()
            .animation(Tema.Movimento.rapido, value: vazio)
            .animation(Tema.Movimento.rapido, value: campoFocado)
            .animation(Tema.Movimento.rapido, value: gravador.aGravar)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Tema.fundo)
        .animation(Tema.Movimento.suave, value: gravador.mensagem)
    }

    private func enviar(_ pedido: String? = nil) {
        let mensagem = pedido ?? texto
        // Enquanto a Lumi pensa, o texto fica no campo em vez de se perder.
        guard !conversa.aPensar, !mensagem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if pedido == nil {
            texto = ""
            gravador.limpar()
        }
        Task { await conversa.enviar(mensagem, sugestao: pedido != nil) }
    }
}

/// A Lumi de mão na cara e uma bolha com três pontos que saltam em onda,
/// como quem escreve numa app de mensagens, e o texto "A pensar…" para não
/// haver dúvida. Com "Reduzir movimento", os pontos ficam quietos.
private struct APensar: View {
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            PersonagemDaLumi(lado: 34, estado: .aPensar)
            // Funcional (diz que se espera), não decorativo: só existe
            // enquanto a Lumi responde.
            TimelineView(.animation(paused: reduzirMovimento)) { contexto in
                let t = contexto.date.timeIntervalSinceReferenceDate
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { i in
                        let fase = max(0, sin(t * 6 - Double(i) * 0.9))
                        Circle()
                            .fill(Tema.castanho)
                            .frame(width: 8, height: 8)
                            .opacity(reduzirMovimento ? 0.7 : 0.35 + 0.65 * fase)
                            .offset(y: reduzirMovimento ? 0 : -3.5 * fase)
                    }
                }
            }
            .padding(.horizontal, 18)
            .frame(height: 44)
            .modifier(BolhaDaLumi())
        }
        .accessibilityElement()
        .accessibilityLabel("A Lumi está a pensar")
    }
}

/// O fundo das falas da Lumi: superfície com contorno fino e o canto de
/// baixo, do lado dela, menos redondo (a "cauda").
private struct BolhaDaLumi: ViewModifier {
    private var forma: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 20, bottomLeadingRadius: 6,
            bottomTrailingRadius: 20, topTrailingRadius: 20,
            style: .continuous
        )
    }

    func body(content: Content) -> some View {
        content
            .background(Tema.superficie, in: forma)
            .overlay { forma.strokeBorder(Tema.separador, lineWidth: 0.5) }
    }
}

/// Uma resposta da Lumi. Acabada de chegar, o balão abre-se com mola a
/// partir da Lumi, o texto escreve-se letra a letra (cada uma desvanece e
/// assenta) e só depois chegam os cartões e as sugestões. As do histórico
/// aparecem já inteiras; com "Reduzir movimento", também.
private struct RespostaDaLumi<Extra: View>: View {
    let texto: String
    let viva: Bool
    let aoAcabar: () -> Void
    @ViewBuilder let extra: () -> Extra

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var progresso: Double
    @State private var aberta: Bool
    @State private var mostrarExtra: Bool

    init(texto: String, viva: Bool, escrever: Bool, aoAcabar: @escaping () -> Void, @ViewBuilder extra: @escaping () -> Extra) {
        self.texto = texto
        self.viva = viva
        self.aoAcabar = aoAcabar
        self.extra = extra
        _progresso = State(initialValue: escrever ? 0 : 1)
        _aberta = State(initialValue: !escrever)
        _mostrarExtra = State(initialValue: !escrever)
    }

    /// Rápido o bastante para não fazer esperar: ~70 letras por segundo,
    /// nunca mais de 2 s.
    private var duracao: Double { min(max(Double(texto.count) / 70, 0.35), 2) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 8) {
                PersonagemDaLumi(lado: 34, estado: viva ? .contente : .repouso, animado: viva)
                Text(texto)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .textRenderer(EscritaDaLumi(progresso: progresso))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .modifier(BolhaDaLumi())
                    .scaleEffect(aberta ? 1 : 0.4, anchor: .bottomLeading)
                    .opacity(aberta ? 1 : 0)
                Spacer(minLength: 24)
            }
            if mostrarExtra {
                extra()
                    .transition(.opacity.combined(with: .offset(y: 12)))
            }
        }
        .task {
            guard progresso < 1 else { return }
            if reduzirMovimento {
                progresso = 1; aberta = true; mostrarExtra = true
                aoAcabar()
                return
            }
            withAnimation(.spring(duration: 0.4, bounce: 0.35)) { aberta = true }
            try? await Task.sleep(for: .seconds(0.12))
            withAnimation(.linear(duration: duracao)) { progresso = 1 }
            try? await Task.sleep(for: .seconds(duracao))
            withAnimation(.spring(duration: 0.45, bounce: 0.2)) { mostrarExtra = true }
            aoAcabar()
        }
    }
}

/// Desenha o texto até onde vai a escrita: cada letra aparece um pouco
/// depois da anterior, a desvanecer e a subir 3 pt. O texto ocupa logo o
/// lugar todo, por isso o balão não salta enquanto se escreve.
private struct EscritaDaLumi: TextRenderer, Animatable {
    var progresso: Double

    var animatableData: Double {
        get { progresso }
        set { progresso = newValue }
    }

    func draw(layout: Text.Layout, in contexto: inout GraphicsContext) {
        let letras = layout.flatMap { $0 }.flatMap { $0 }
        guard progresso < 1 else {
            for letra in letras { contexto.draw(letra) }
            return
        }
        // Quantas letras estão a meio de aparecer ao mesmo tempo.
        let janela = 8.0
        let frente = progresso * (Double(letras.count) + janela)
        for (i, letra) in letras.enumerated() {
            let t = min(max((frente - Double(i)) / janela, 0), 1)
            guard t > 0 else { break }
            var copia = contexto
            copia.opacity = t
            copia.translateBy(x: 0, y: (1 - t) * 3)
            copia.draw(letra)
        }
    }
}

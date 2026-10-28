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
    @State private var conversa = ConversaDaLumi.partilhada
    @State private var verDocumentos = false
    /// Acena só quando aparece; depois fica em repouso.
    @State private var jaAcenou = false
    @State private var documentoAberto: DocumentoAberto?
    @State private var texto = ""
    @State private var gravador = GravadorDeVoz()
    @State private var ajustar: AjusteAberto?
    @State private var organizar = false
    @State private var confirmarApagar = false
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
            topo
            ScrollViewReader { leitor in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if conversa.mensagens.isEmpty {
                            boasVindas
                        }
                        ForEach(conversa.mensagens) { mensagem in
                            bolha(mensagem)
                                .id(mensagem.id)
                                .transition(reduzirMovimento ? .opacity : .opacity.combined(with: .offset(y: 12)))
                        }
                        if conversa.aPensar {
                            APensar().id("a-pensar")
                        }
                        Color.clear.frame(height: 8).id("fim")
                    }
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.top, 12)
                }
                .scrollDismissesKeyboard(.interactively)
                // Vazia, começa em cima (a Lumi à vista); com conversa, no fim.
                .defaultScrollAnchor(conversa.mensagens.isEmpty ? .top : .bottom)
                .onChange(of: conversa.mensagens.count) {
                    withAnimation(.snappy) { leitor.scrollTo("fim", anchor: .bottom) }
                }
                .onChange(of: conversa.aPensar) {
                    withAnimation(.snappy) { leitor.scrollTo("fim", anchor: .bottom) }
                }
                .onAppear { if !conversa.mensagens.isEmpty { leitor.scrollTo("fim", anchor: .bottom) } }
            }
            barraDeEscrita
        }
        .background(Tema.fundo.ignoresSafeArea())
        .animation(.snappy, value: conversa.mensagens)
        .animation(.snappy, value: conversa.aPensar)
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
                conversa.apagarConversa()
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
        .confirmationDialog("Apagar a conversa?", isPresented: $confirmarApagar, titleVisibility: .visible) {
            Button("Apagar", role: .destructive) { withAnimation { conversa.apagarConversa() } }
        } message: {
            Text("A conversa só existe neste iPhone. Os teus dados na Lume não mudam.")
        }
    }

    private var rendimentoDoMes: Decimal {
        let agora = Calendar.current.dateComponents([.year, .month], from: .now)
        return definicoes.first { $0.ano == agora.year && $0.mes == agora.month }?.rendimentoEsperado ?? .zero
    }

    // MARK: - Topo

    private var topo: some View {
        HStack(alignment: .center, spacing: 10) {
            if !emSeparador {
                BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
            }
            VStack(alignment: .leading, spacing: 2) {
                Legenda("A tua assistente")
                Text("Lumi")
                    .font(Tema.fonte(27, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            Button { verDocumentos = true } label: {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.tinta)
                    .frame(width: 42, height: 42)
                    .background(Tema.bege, in: Circle())
            }
            .buttonStyle(EscalaAoTocar())
            .accessibilityLabel("Banco de documentos")
            Menu {
                Button("Banco de documentos", systemImage: "doc.text.magnifyingglass") { verDocumentos = true }
                Button("Apagar conversa", systemImage: "trash", role: .destructive) { confirmarApagar = true }
                    .disabled(conversa.mensagens.isEmpty)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Tema.tinta)
                    .frame(width: 42, height: 42)
                    .background(Tema.bege, in: Circle())
            }
            .accessibilityLabel("Mais opções")
        }
        .padding(.horizontal, Tema.margemDoEcra)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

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
                // escreve, fica atenta.
                MascoteInterativa(
                    humor: campoFocado || !texto.isEmpty ? .atenta : (jaAcenou ? .repouso : .ola),
                    altura: 150,
                    frase: { conversa.fraseRapida() }
                )
                Text(saudacao)
                    .font(Tema.fonte(30, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Pergunta-me sobre o teu dinheiro ou pede-me um documento. Respondo com os teus dados da Lume e só mudo alguma coisa quando confirmares.")
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tintaSuave)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .task {
                try? await Task.sleep(for: .seconds(2.5))
                jaAcenou = true
            }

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

    @ViewBuilder
    private func bolha(_ mensagem: MensagemDaLumi) -> some View {
        switch mensagem.autor {
        case .pessoa:
            HStack {
                Spacer(minLength: 48)
                Text(mensagem.texto)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Tema.cafe, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        case .lumi:
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 8) {
                    // Só a resposta mais recente ganha vida (ri-se quando
                    // chega); as anteriores ficam quietas.
                    MascoteLumi(
                        humor: mensagem.id == conversa.mensagens.last?.id && !conversa.aPensar ? .contente : .parada,
                        altura: 36
                    )
                    .padding(.top, -6)
                    Text(mensagem.texto)
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 3)
                }
                ForEach(Array(mensagem.cartoes.enumerated()), id: \.offset) { indice, cartao in
                    vista(cartao, mensagem: mensagem.id, indice: indice)
                }
                if mensagem.id == conversa.mensagens.last?.id, !mensagem.sugestoes.isEmpty, !conversa.aPensar {
                    sugestoes(mensagem.sugestoes)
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
            BotaoLume(titulo: String(localized: "Abrir o banco de documentos"), simbolo: "doc.text.magnifyingglass") { verDocumentos = true }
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
                            .frame(height: 36)
                            .background(Tema.superficie, in: Capsule())
                            .overlay(Capsule().strokeBorder(Tema.separador))
                    }
                    .buttonStyle(EscalaAoTocar())
                }
            }
            .padding(.leading, 36)
        }
        .scrollClipDisabled()
    }

    // MARK: - Escrever

    private var barraDeEscrita: some View {
        let vazio = texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: 6) {
            if let aviso = gravador.mensagem {
                Text(aviso)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("", text: $texto, prompt: Text(gravador.aGravar ? "A ouvir…" : "Pergunta à Lumi…").foregroundStyle(Tema.placeholder), axis: .vertical)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(1...5)
                    .focused($campoFocado)
                    .submitLabel(.send)
                    .onSubmit { enviar() }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Tema.separador))

                Button {
                    if vazio || gravador.aGravar {
                        Task { await gravador.alternar() }
                    } else {
                        enviar()
                    }
                } label: {
                    Image(systemName: gravador.aGravar ? "stop.fill" : (vazio ? "mic.fill" : "arrow.up"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Tema.ouro)
                        .frame(width: 46, height: 46)
                        .background(Tema.douradoDaBarra, in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.pulse, isActive: gravador.aGravar)
                }
                .buttonStyle(EscalaAoTocar())
                .disabled(conversa.aPensar)
                .accessibilityLabel(gravador.aGravar ? "Parar de ouvir" : (vazio ? "Falar" : "Enviar"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Tema.fundo)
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

/// O sinal da Lumi: o símbolo da Lume num círculo areia.
/// A Lumi de mão na cara e três pontos a respirar enquanto pensa.
private struct APensar: View {
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            MascoteLumi(humor: .aPensar, altura: 36)
            TimelineView(.animation(minimumInterval: 0.15, paused: reduzirMovimento)) { contexto in
                let t = contexto.date.timeIntervalSinceReferenceDate
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .fill(Tema.castanho)
                            .frame(width: 7, height: 7)
                            .opacity(reduzirMovimento ? 0.6 : 0.3 + 0.7 * max(0, sin(t * 4 - Double(i) * 0.7)))
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(Tema.superficie, in: Capsule())
        }
        .accessibilityElement()
        .accessibilityLabel("A Lumi está a pensar")
    }
}

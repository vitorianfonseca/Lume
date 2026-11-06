import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Modo de entrada do registo — texto, voz ou talão.
enum ModoDeRegisto: String, CaseIterable, Identifiable {
    case texto = "Texto"
    case voz = "Voz"
    case talao = "Talão"

    var id: String { rawValue }

    var simbolo: String {
        switch self {
        case .texto: "character.cursor.ibeam"
        case .voz: "mic"
        case .talao: "camera"
        }
    }

    /// A legenda explica o fluxo de cada modo em três passos — contexto,
    /// não slogan (auditoria UX). O título fica sempre "Registar".
    var legenda: String {
        switch self {
        case .texto: String(localized: "ESCREVE. CONFIRMA. FEITO.")
        case .voz: String(localized: "FALA. CONFIRMA. FEITO.")
        case .talao: String(localized: "FOTOGRAFA. CONFIRMA. FEITO.")
        }
    }
}

/// O ecrã Registar: texto (com pré-visualização ao vivo, exemplos e os
/// últimos registos), voz (o cartão é o botão do microfone, com os estados
/// a ouvir / a perceber / erro / sem permissão) e talão (fotografar ou
/// escolher da galeria).
struct RegistarView: View {
    @Environment(\.seletorDoInicio) private var seletorDoInicio
    @Environment(\.modelContext) private var contexto
    @Environment(\.openURL) private var abrirURL
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @Query(sort: \Transacao.data, order: .reverse) private var transacoes: [Transacao]
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    /// Editável em Perfil → Garantias; por defeito, o do ficheiro de regras.
    @AppStorage("valorMinimoDeGarantia") private var valorMinimoDeGarantiaTexto = ""
    @State private var transacaoParaGarantia: Transacao?

    @Binding var modo: ModoDeRegisto
    /// Sobe a cada vez que se chega aqui por um atalho que promete "já a
    /// ouvir" (Botão de Ação, Centro de Controlo) — a gravação arranca só.
    var pedidoDeEscuta = 0
    /// Se este é o separador visível agora — o TabView mantém todos os
    /// separadores vivos, por isso a animação do exemplo tinha de ser
    /// travada à mão quando não é este o ecrã à vista, senão corria para
    /// sempre em fundo (ela sentiu a app mais lenta por causa disto).
    var ativo = true
    /// Uma compra habitual registada pelo widget: mostra-se a confirmação
    /// com "Desfazer", como se o toque tivesse sido aqui.
    var registadoDeFora: Binding<Transacao?> = .constant(nil)

    @State private var viewModel = HojeViewModel()
    @State private var gravador = GravadorDeVoz()
    @State private var fotoDeTalao: PhotosPickerItem?
    @State private var proposta: PropostaDeTransacao?
    /// Leitura ao vivo (valor + categoria) do que se escreve ou se diz.
    @State private var propostaEmDireto: PropostaDeTransacao?
    @State private var contaEscolhida: Conta?
    /// A conta do movimento repetido, aplicada quando a proposta chega.
    @State private var contaDoRepetido: Conta?
    @State private var inicioDaGravacao: Date?
    @State private var mostrarFototeca = false
    @State private var mostrarEscolhaDaOrigem = false
    @State private var mostrarCamara = false
    @State private var mostrarEdicaoDoTalao = false
    @State private var mostrarGuardado = false
    @State private var receitaParaDividir: ValorParaDividir?
    /// Dinheiro que entra com o mês já dividido: a Lumi reparte-o por cima.
    @State private var receitaParaALumi: ValorParaDividir?
    @State private var toquesNosExemplos = 0
    /// As boas-vindas: aparecem até se fechar o cartão ou até ao primeiro
    /// registo. Antes voltavam em cada arranque da app, e cansavam.
    @AppStorage("boasVindasDoRegistoFechadas") private var boasVindasFechadas = false
    /// O que acabou de ficar guardado, para a confirmação no fundo do ecrã.
    @State private var guardadoAgora: Guardado?
    /// O movimento que um toque numa compra habitual acabou de criar —
    /// o cartão de confirmação deixa desfazê-lo.
    @State private var registadoComUmToque: Transacao?
    @State private var habituaisRegistados = 0
    /// O texto do exemplo que se vai escrevendo e apagando no campo vazio.
    @State private var textoDoExemploAnimado = ""
    @FocusState private var campoFocado: Bool

    /// Exemplos tocáveis do modo texto — incluem uma receita, para se ver
    /// que também se regista dinheiro a entrar. Na língua da app: o
    /// interpretador por regras percebe português e inglês.
    private let exemplos = [
        String(localized: "café 1,20", comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
        String(localized: "jantar 25 ontem", comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
        String(localized: "Uber 8,40", comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
        String(localized: "Recebi 1450 de salário", comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                cabecalho
                    .entrada(0)
                if mostrarBoasVindas {
                    banner
                        .transition(.cartao)
                }
                SeletorSegmentado(
                    opcoes: ModoDeRegisto.allCases,
                    escolhida: $modo,
                    titulo: \.rawValue,
                    simbolo: { $0.simbolo }
                )
                .entrada(1)
                entrada
                    .entrada(2)
                if viewModel.aInterpretar, modo == .texto {
                    // Na voz, é o próprio círculo que mostra "A perceber…";
                    // no talão, é o papel que mostra "A ler o talão…".
                    ProgressView("A perceber…")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(maxWidth: .infinity)
                        .transition(.opacity)
                } else if proposta != nil, !aReverTalao {
                    // No talão, o resultado vive dentro do próprio painel.
                    percebido
                        .transition(.cartao)
                }
                if let mensagem = viewModel.mensagemDeErro, modo != .voz {
                    // Na voz, o erro tem o seu próprio estado no cartão.
                    Label(mensagem, systemImage: "exclamationmark.circle")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.negativo)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.deslizarDeCima)
                }
            }
            .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: proposta != nil)
            .animation(Tema.Movimento.ou(Tema.Movimento.suave, reduzir: reduzirMovimento), value: viewModel.aInterpretar)
            .animation(Tema.Movimento.ou(Tema.Movimento.rapido, reduzir: reduzirMovimento), value: viewModel.mensagemDeErro)
            .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: mostrarBoasVindas)
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .scrollDismissesKeyboard(.interactively)
        .sensoryFeedback(.success, trigger: viewModel.gravacoes)
        .sensoryFeedback(.selection, trigger: toquesNosExemplos)
        .overlay(alignment: .bottom) {
            if mostrarGuardado, let guardadoAgora {
                ConfirmacaoDeGuardado(guardado: guardadoAgora, aoDesfazer: registadoComUmToque.map { transacao in
                    { desfazer(transacao) }
                })
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.bottom, 10)
                    .transition(
                        reduzirMovimento
                            ? .opacity
                            : .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.96, anchor: .bottom))
                    )
                    .accessibilityHidden(registadoComUmToque == nil)
            }
        }
        // Pré-visualização ao vivo: espera 250 ms depois da última tecla (ou
        // da última palavra ditada) e lê a frase com as regras locais.
        .task(id: viewModel.textoDeRegisto) {
            let texto = viewModel.textoDeRegisto
            guard !texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                propostaEmDireto = nil
                return
            }
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            propostaEmDireto = await viewModel.preVisualizar(texto, categorias: categorias)
        }
        .onChange(of: viewModel.proposta) {
            proposta = viewModel.proposta
            // Cada registo novo começa na conta principal (ou na do
            // movimento repetido); só muda se a pessoa a trocar no cartão.
            if proposta != nil {
                contaEscolhida = contaDoRepetido ?? contas.first(where: \.principal) ?? contas.first
            }
            contaDoRepetido = nil
        }
        .onChange(of: viewModel.gravacoes) {
            registadoComUmToque = nil
            mostrarConfirmacao(anuncio: viewModel.resumoDaGravacao, duracao: 2.6)
        }
        .task(id: registadoDeFora.wrappedValue?.id) {
            guard let transacao = registadoDeFora.wrappedValue else { return }
            registadoDeFora.wrappedValue = nil
            registadoComUmToque = transacao
            guardadoAgora = Guardado(de: transacao)
            habituaisRegistados += 1
        }
        .onChange(of: habituaisRegistados) {
            // Com um toque não há revisão antes: a confirmação fica mais
            // tempo, com "Desfazer".
            mostrarConfirmacao(anuncio: String(localized: "Guardado"), duracao: 4)
        }
        .task(id: transacoes.count) {
            RegistoDeHabituais.publicar(habituais)
        }
        // Chegar ao Registar não abre o teclado: ela quer ver o ecrã
        // primeiro e tocar no campo quando quiser escrever.
        .onChange(of: fotoDeTalao) {
            guard let item = fotoDeTalao else { return }
            fotoDeTalao = nil
            Task {
                guard let dados = try? await item.loadTransferable(type: Data.self) else { return }
                await viewModel.interpretarTalao(dados, categorias: categorias)
            }
        }
        .onChange(of: modo) {
            // Trocar de modo recomeça o registo — o resultado de um modo
            // não pode ficar pendurado debaixo dos painéis dos outros.
            if gravador.aGravar { gravador.parar() }
            gravador.limpar()
            proposta = nil
            viewModel.proposta = nil
            viewModel.mensagemDeErro = nil
        }
        .onChange(of: gravador.transcricao) {
            guard gravador.aGravar else { return }
            viewModel.textoDeRegisto = gravador.transcricao
        }
        .onChange(of: pedidoDeEscuta) {
            guard modo == .voz, !gravador.aGravar else { return }
            alternarVoz()
        }
        .onChange(of: gravador.aGravar) { antes, agora in
            inicioDaGravacao = agora ? .now : nil
            // Parou de ouvir (por toque ou por silêncio): analisa o que se disse.
            guard antes, !agora, modo == .voz,
                  !viewModel.textoDeRegisto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return }
            interpretar(origem: .voz)
        }
        .sheet(item: $receitaParaDividir) { receita in
            DividirRendimentoView(valor: receita.valor)
        }
        .fullScreenCover(item: $receitaParaALumi) { receita in
            LumiView(pedidoInicial: (
                .repartir(receita.valor),
                String(localized: "Recebi \(FormatadorDeMoeda.texto(receita.valor)). Reparte por mim.")
            ))
        }
        .sheet(item: $transacaoParaGarantia) { transacao in
            SugerirGarantiaView(transacao: transacao)
        }
        .fullScreenCover(isPresented: $mostrarCamara) {
            CamaraDoTalao { dados in
                Task { await viewModel.interpretarTalao(dados, categorias: categorias) }
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $mostrarEdicaoDoTalao) {
            if let atual = proposta {
                CartaoDeConfirmacaoView(
                    proposta: atual,
                    categorias: categorias,
                    titulo: String(localized: "EDITAR DETALHES"),
                    textoDeConfirmacao: String(localized: "Aplicar"),
                    aoConfirmar: { editada in
                        proposta = editada
                        mostrarEdicaoDoTalao = false
                    },
                    aoCancelar: { mostrarEdicaoDoTalao = false },
                    fraseOriginal: viewModel.textoDeRegisto,
                    conta: contaEscolhida,
                    aoEscolherConta: { contaEscolhida = $0 }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: - Cabeçalho

    /// Depois de uma gravação de voz, o ecrã mostra "DISSESTE" e o cartão de revisão.
    private var aReverVoz: Bool {
        proposta != nil && viewModel.origemDoRegisto == .voz && modo == .voz
    }

    private var cabecalho: some View {
        // Título fixo: é o seletor que diz em que modo se está.
        VStack(alignment: .leading, spacing: 12) {
            CabecalhoDeEcra(
                legenda: aReverVoz ? String(localized: "REGISTADO POR VOZ") : modo.legenda,
                titulo: "Registar"
            ) {
                BotaoDeExplicacao(titulo: "Registar", pontos: [
                    PontoDeExplicacao("text.bubble", "Escreve como falas", "Uma despesa ou uma receita, numa frase. Toca num exemplo para experimentar."),
                    PontoDeExplicacao("mic", "Ou fala", "Diz o que gastaste. A gravação só é guardada depois de confirmares."),
                    PontoDeExplicacao("camera", "Ou fotografa o talão", "A fotografia fica associada ao movimento."),
                    PontoDeExplicacao("checkmark.circle", "Revês antes de guardar", "Toca em Rever e guardar. Nada fica guardado sem confirmares."),
                    PontoDeExplicacao("arrow.clockwise", "Repetir um registo", "Toca num dos últimos registos para o registar outra vez, com a data de hoje."),
                ])
            }
            // Resumo | Registar, por baixo do título (como no Planear).
            seletorDoInicio
        }
    }

    /// As boas-vindas só fazem sentido antes do primeiro registo.
    private var mostrarBoasVindas: Bool {
        !boasVindasFechadas && transacoes.isEmpty
    }

    /// Saudação de abertura até ao primeiro registo — a app abre aqui, por
    /// isso é a primeira coisa a aparecer. Diz o próximo passo em concreto,
    /// em vez de descrever a app.
    private var banner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image("SimboloLume")
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 26)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Regista o teu primeiro gasto")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Por exemplo, “café 1,20”. Nada fica guardado sem confirmares.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 28)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            // Um círculo de 32 a 8 pt do canto: concêntrico com o raio de
            // 24 do cartão (24 − 16 = 8). O alvo tem 44 pt.
            Button {
                boasVindasFechadas = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(width: 32, height: 32)
                    .background(Tema.superficie.opacity(0.6), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(EscalaAoTocar())
            .padding(2)
            .accessibilityLabel("Fechar boas-vindas")
        }
        .cartaoCafe()
    }

    // MARK: - Entrada por modo

    @ViewBuilder
    private var entrada: some View {
        switch modo {
        case .texto:
            entradaDeTexto
            if !viewModel.aInterpretar, proposta == nil { acoesDoTexto }
        case .voz:
            // Na revisão, o painel dá lugar ao cartão "DISSESTE".
            if aReverVoz {
                disseste
            } else {
                entradaDeVoz
            }
        case .talao: entradaDeTalao
        }
    }

    // MARK: Texto

    private var entradaDeTexto: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("O que gastaste ou recebeste?")
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
            TextField(
                "Registo",
                text: $viewModel.textoDeRegisto,
                prompt: Text(textoDoExemploAnimado).foregroundStyle(Tema.placeholder),
                axis: .vertical
            )
            .font(Tema.fonte(21, .medium))
            .foregroundStyle(Tema.tinta)
            .lineLimit(2...4)
            .focused($campoFocado)
            .submitLabel(.done)
            .task(id: ativo) {
                guard ativo else { return }
                await animarExemplos()
            }
            .onChange(of: viewModel.textoDeRegisto) { _, texto in
                // Num campo de várias linhas o Enter insere uma quebra de
                // linha em vez de submeter: apanha-se aqui e analisa-se.
                guard texto.contains("\n") else { return }
                viewModel.textoDeRegisto = texto.replacingOccurrences(of: "\n", with: " ")
                    .trimmingCharacters(in: .whitespaces)
                if podeInterpretar { interpretar() }
            }

            Divider()
                .overlay(Tema.separador)
                .padding(.top, 6)

            // A pré-visualização ao vivo do que a Lume percebeu.
            HStack(spacing: 8) {
                if let direto = propostaEmDireto {
                    previsao(direto)
                } else {
                    Text("Escreve o valor e o que foi.")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.placeholder)
                    Spacer(minLength: 8)
                    Text("Hoje, \(Date.now.formatted(.dateTime.hour().minute().locale(FormatadorDeMoeda.localidade)))")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
            }
            .frame(minHeight: 28)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }

    /// Escreve e apaga os exemplos, um a um, enquanto o campo estiver vazio
    /// — mostra o que se pode escrever sem precisar de um texto de ajuda à
    /// parte. Com "Reduzir movimento", fica só o primeiro exemplo, fixo.
    private func animarExemplos() async {
        guard !reduzirMovimento else {
            textoDoExemploAnimado = exemplos.first ?? ""
            return
        }
        while !Task.isCancelled {
            for exemplo in exemplos {
                await aguardarCampoVazio()
                await escrever(exemplo)
                try? await Task.sleep(for: .seconds(1.1))
                await aguardarCampoVazio()
                await apagarExemplo()
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }

    private func aguardarCampoVazio() async {
        while !Task.isCancelled, !viewModel.textoDeRegisto.isEmpty {
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    private func escrever(_ exemplo: String) async {
        textoDoExemploAnimado = ""
        for caracter in exemplo {
            guard !Task.isCancelled, viewModel.textoDeRegisto.isEmpty else { return }
            textoDoExemploAnimado.append(caracter)
            try? await Task.sleep(for: .milliseconds(45))
        }
    }

    private func apagarExemplo() async {
        while !textoDoExemploAnimado.isEmpty {
            guard !Task.isCancelled, viewModel.textoDeRegisto.isEmpty else { return }
            textoDoExemploAnimado.removeLast()
            try? await Task.sleep(for: .milliseconds(22))
        }
    }

    /// "12,50 € · Restauração · Hoje" — em chip de valor + detalhe.
    private func previsao(_ lida: PropostaDeTransacao) -> some View {
        let receita = lida.tipo == .receita
        let detalhe = [
            receita ? String(localized: "Receita") : nil,
            lida.nomeDaCategoria?.traduzido ?? (receita ? nil : String(localized: "Sem categoria")),
            dataCurta(lida.data),
        ].compactMap { $0 }.joined(separator: " · ")
        return HStack(spacing: 8) {
            Text(receita ? "+\(FormatadorDeMoeda.texto(lida.valor))" : FormatadorDeMoeda.texto(lida.valor))
                .font(Tema.fonte(12, .semibold))
                .monospacedDigit()
                .foregroundStyle(receita ? AnyShapeStyle(Tema.positivo) : Tema.ouro)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Tema.areia, in: Capsule())
            Text(detalhe)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Percebido: \(FormatadorDeMoeda.texto(lida.valor)), \(detalhe)")
    }

    private func dataCurta(_ data: Date) -> String {
        let calendario = Calendar.current
        if calendario.isDateInToday(data) { return String(localized: "Hoje") }
        if calendario.isDateInYesterday(data) { return String(localized: "Ontem") }
        return data.formatted(.dateTime.day().month(.abbreviated).locale(FormatadorDeMoeda.localidade))
    }

    /// Há texto para analisar e nada em curso.
    private var podeInterpretar: Bool {
        !viewModel.textoDeRegisto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !viewModel.aInterpretar
    }

    /// Por baixo do campo: "Analisar", os exemplos tocáveis e os últimos registos.
    @ViewBuilder
    private var acoesDoTexto: some View {
        // O botão diz o próximo passo: vazio, pede a frase (e fica no
        // cinzento dos desativados); com texto, diz o que vem a seguir.
        // "Analisar" era vago e, cinzento, não explicava porquê.
        BotaoLume(
            titulo: podeInterpretar ? String(localized: "Rever e guardar") : String(localized: "Escreve primeiro o que gastaste"),
            simbolo: podeInterpretar ? "arrow.right" : nil
        ) { interpretar() }
            .disabled(!podeInterpretar)
            .animation(Tema.Movimento.ou(Tema.Movimento.rapido, reduzir: reduzirMovimento), value: podeInterpretar)

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Ilustracao(tipo: .balao, escala: 0.42)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Escreve como falas")
                        .font(Tema.fonte(14, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("Uma despesa ou uma receita, numa frase.")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            FilaDeChips {
                ForEach(exemplos, id: \.self) { exemplo in
                    Button {
                        toquesNosExemplos += 1
                        viewModel.mensagemDeErro = nil
                        viewModel.textoDeRegisto = exemplo
                    } label: {
                        Text(exemplo)
                            .font(Tema.fonte(13, .medium))
                            .foregroundStyle(Tema.tinta)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(Tema.superficie, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(EscalaAoTocar())
                    .accessibilityHint("Preenche o campo com este exemplo")
                }
            }
        }
        .padding(14)
        .cartaoCafe()

        comprasHabituais
        ultimosRegistos
    }

    /// Os três movimentos mais recentes e diferentes entre si (sem os
    /// pagamentos de recorrentes, que já entram sozinhos).
    private var ultimos: [Transacao] {
        var vistos = Set<String>()
        var escolhidos: [Transacao] = []
        for transacao in transacoes where transacao.recorrente == nil {
            let chave = "\(transacao.tipo.rawValue)|\((transacao.loja ?? transacao.descricao).lowercased())|\(transacao.valor)"
            guard vistos.insert(chave).inserted else { continue }
            escolhidos.append(transacao)
            if escolhidos.count == 3 { break }
        }
        return escolhidos
    }

    @ViewBuilder
    private var ultimosRegistos: some View {
        let lista = ultimos
        if !lista.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                TituloDeSeccao(titulo: "Últimos registos")
                VStack(spacing: 0) {
                    ForEach(Array(lista.enumerated()), id: \.element.persistentModelID) { indice, transacao in
                        if indice > 0 {
                            Divider().overlay(Tema.separador)
                        }
                        Button { repetir(transacao) } label: {
                            HStack(spacing: 10) {
                                LinhaDeTransacao(transacao: transacao)
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Tema.ouro)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(EscalaAoTocar())
                        .accessibilityHint("Regista outra vez, com a data de hoje")
                    }
                }
                .padding(.horizontal, 16)
                .cartao()
            }
        }
    }

    // MARK: Voz

    /// Os estados do ecrã de voz.
    private enum EstadoDaVoz: Equatable {
        case inicial
        case aOuvir
        case aPerceber
        case erro(String)
        case semPermissao(String)
    }

    private var estadoDaVoz: EstadoDaVoz {
        if gravador.aGravar { return .aOuvir }
        if viewModel.aInterpretar { return .aPerceber }
        if case .semPermissao(let motivo) = gravador.estado { return .semPermissao(motivo) }
        if let motivo = gravador.mensagem { return .erro(motivo) }
        // A análise falhou (sem valor): a mensagem do texto, dita para a voz.
        if viewModel.mensagemDeErro != nil, viewModel.origemDoRegisto == .voz {
            return .erro(String(localized: "Não encontrei um valor no que disseste. Experimenta dizer “café 1,20”."))
        }
        return .inicial
    }

    /// O cartão areia com a frase gravada, por cima da revisão.
    private var disseste: some View {
        VStack(alignment: .leading, spacing: 12) {
            Legenda("Disseste")
            Text("“\(viewModel.textoDeRegisto)”")
                .font(Tema.fonte(22, .medium))
                .foregroundStyle(Tema.tinta)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .cartaoCafe()
    }

    private var entradaDeVoz: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch estadoDaVoz {
            case .semPermissao(let motivo):
                cartaoDeProblema(
                    simbolo: "mic.slash",
                    titulo: String(localized: "Sem acesso ao microfone"),
                    mensagem: motivo,
                    botao: BotaoLume(titulo: "Abrir Definições", simbolo: "gear") { abrirDefinicoes() }
                )
            case .erro(let motivo):
                cartaoDeProblema(
                    simbolo: "exclamationmark.bubble",
                    titulo: String(localized: "Não deu para perceber"),
                    mensagem: motivo,
                    botao: BotaoLume(titulo: "Tentar outra vez", simbolo: "arrow.clockwise") { alternarVoz() }
                )
            case .inicial, .aOuvir, .aPerceber:
                botaoDoMicrofone
            }

            if (gravador.aGravar || viewModel.aInterpretar), !viewModel.textoDeRegisto.isEmpty {
                transcricaoEmDireto
            }

            if estadoDaVoz == .inicial {
                exemplosFalados
            }

            Text("A gravação só é guardada depois de confirmares.")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
        }
    }

    /// De volta ao desenho anterior: a moeda, o estado em texto e um botão
    /// próprio por baixo — não um círculo gigante que é o próprio botão.
    private var botaoDoMicrofone: some View {
        let estado = estadoDaVoz
        return VStack(spacing: 14) {
            VStack(spacing: 14) {
                Image("SimboloLume")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 60, height: 56)
                    .pulso(estado == .aOuvir)
                    .accessibilityHidden(true)
                switch estado {
                case .aOuvir:
                    Text("A ouvir…")
                        .font(Tema.fonte(23, .medium))
                        .foregroundStyle(Tema.tinta)
                    // A onda dourada: sobe com a voz, assenta no silêncio.
                    BarrasDeVoz(nivel: gravador.nivel)
                        .frame(width: 270, height: 55)
                    if let inicio = inicioDaGravacao {
                        TimelineView(.periodic(from: inicio, by: 1)) { contextoDeTempo in
                            let segundos = max(0, Int(contextoDeTempo.date.timeIntervalSince(inicio)))
                            Text(String(format: "%02d:%02d", segundos / 60, segundos % 60))
                                .font(Tema.fonte(12, .medium))
                                .monospacedDigit()
                                .foregroundStyle(Tema.douradoEscuro)
                        }
                    }
                case .aPerceber:
                    Text("A perceber…")
                        .font(Tema.fonte(23, .medium))
                        .foregroundStyle(Tema.tinta)
                default:
                    Text("Diz o que gastaste")
                        .font(Tema.fonte(23, .medium))
                        .foregroundStyle(Tema.tinta)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .cartaoCafe()

            if estado == .aPerceber {
                ProgressView().frame(maxWidth: .infinity, minHeight: 52)
            } else {
                BotaoLume(titulo: estado == .aOuvir ? String(localized: "Terminar e rever") : String(localized: "Começar a falar"), simbolo: estado == .aOuvir ? "stop.fill" : "mic.fill") {
                    alternarVoz()
                }
            }
        }
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: estado)
        .sensoryFeedback(.impact(weight: .light), trigger: gravador.aGravar)
        .accessibilityElement(children: .combine)
    }

    /// Os estados de erro e de falta de permissão: o que aconteceu e a saída.
    private func cartaoDeProblema(simbolo: String, titulo: String, mensagem: String, botao: BotaoLume) -> some View {
        VStack(spacing: 12) {
            Image(systemName: simbolo)
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(Tema.tintaSuave)
                .frame(width: 72, height: 72)
                .background(Tema.bege, in: Circle())
                .accessibilityHidden(true)
            Text(titulo)
                .font(Tema.fonte(19, .semibold))
                .foregroundStyle(Tema.tinta)
            Text(mensagem)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            botao
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(22)
        .cartao()
    }

    /// O cartão branco da transcrição, com o valor e a categoria ao vivo.
    private var transcricaoEmDireto: some View {
        VStack(alignment: .leading, spacing: 12) {
            Legenda("Transcrição em tempo real")
            Text("“\(viewModel.textoDeRegisto)”")
                .font(Tema.fonte(22, .medium))
                .foregroundStyle(Tema.tinta)
            if let direto = propostaEmDireto {
                previsao(direto)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }

    /// Frases de exemplo para dizer — como os exemplos do modo texto.
    private var exemplosFalados: some View {
        VStack(alignment: .leading, spacing: 10) {
            Legenda("Experimenta dizer")
            ForEach([String(localized: "“Gastei 12,50 no almoço”"), String(localized: "“Uber 8,40 ontem”"), String(localized: "“Recebi 1450 de salário”")], id: \.self) { frase in
                HStack(spacing: 10) {
                    Image(systemName: "quote.bubble")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Tema.ouro)
                        .accessibilityHidden(true)
                    Text(frase)
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao(Tema.bege)
    }

    // MARK: Talão

    /// Reconheceu-se um talão — mostra o cartão-resumo.
    private var aReverTalao: Bool {
        proposta != nil && viewModel.origemDoRegisto == .talao && modo == .talao
    }

    private var entradaDeTalao: some View {
        VStack(spacing: 14) {
            // Antes da fotografia, um talão em branco que se toca para
            // fotografar; depois, o mesmo papel com o que foi lido de verdade.
            Group {
                if let atual = proposta, aReverTalao {
                    talaoLido(atual)
                        .transition(.opacity)
                } else {
                    Button { mostrarEscolhaDaOrigem = true } label: {
                        TalaoADigitalizar(aLer: viewModel.aInterpretar)
                    }
                    .buttonStyle(EscalaAoTocar())
                    .disabled(viewModel.aInterpretar)
                    .accessibilityLabel(viewModel.aInterpretar ? String(localized: "A ler o talão") : String(localized: "Fotografar talão"))
                    .transition(.opacity)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .cartaoCafe()
            .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: aReverTalao)

            if let atual = proposta, aReverTalao {
                talaoReconhecido(atual)
                    .transition(.cartao)
                BotaoLume(titulo: "Confirmar e guardar", simbolo: "checkmark", acao: guardar)
                BotaoLume(titulo: "Fotografar outro", estilo: .texto) { descartar() }
            } else if proposta == nil {
                // De volta a uma só ação, como antes — a escolha entre
                // câmara e galeria fica para quando se toca, não em dois
                // botões lado a lado.
                BotaoLume(titulo: "Fotografar ou escolher talão", simbolo: "camera") {
                    mostrarEscolhaDaOrigem = true
                }
                .disabled(viewModel.aInterpretar)
                .confirmationDialog("Talão", isPresented: $mostrarEscolhaDaOrigem, titleVisibility: .hidden) {
                    Button("Fotografar") { abrirCamara() }
                    Button("Escolher da galeria") { mostrarFototeca = true }
                }
                .photosPicker(isPresented: $mostrarFototeca, selection: $fotoDeTalao, matching: .images)
            }

            Text("A fotografia fica associada ao movimento.")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
                .frame(maxWidth: .infinity)
        }
    }

    /// O cartão "Resultado da leitura" — toca-se para editar.
    private func talaoReconhecido(_ atual: PropostaDeTransacao) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Talão reconhecido")
                    .font(Tema.fonte(12, .medium))
                    .foregroundStyle(Tema.ouro)
                Spacer()
                Image(systemName: "checkmark.circle.fill")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.ouro)
            }
            HStack {
                Text(atual.loja ?? atual.descricao)
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
                Spacer()
                Text(FormatadorDeMoeda.texto(atual.valor))
                    .font(Tema.fonte(23, .medium))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tinta)
            }
            HStack {
                Text(resumoDaLeitura(atual))
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                Spacer()
                Text("Editar")
                    .font(Tema.fonte(12, .medium))
                    .textoDourado()
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .contentShape(Rectangle())
        .onTapGesture { mostrarEdicaoDoTalao = true }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Toca para editar os detalhes")
    }

    private func resumoDaLeitura(_ atual: PropostaDeTransacao) -> String {
        let conta = contaEscolhida ?? contas.first(where: \.principal) ?? contas.first
        let nomeDaConta = conta.map { $0.principal ? String(localized: "Conta principal") : $0.nome }
        return [atual.nomeDaCategoria?.traduzido ?? String(localized: "Sem categoria"), nomeDaConta]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    /// O talão depois da leitura, com o design do frame (papel branco, tipos
    /// monoespaçados, picotados) mas com a informação real: loja, data,
    /// linhas de produto e total. Loja e total seguem as correções feitas
    /// em "Editar detalhes".
    private func talaoLido(_ atual: PropostaDeTransacao) -> some View {
        let leitura = viewModel.leituraDoTalao
        let data = (leitura?.data ?? atual.data)
            .formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(FormatadorDeMoeda.localidade))
        return PapelDeTalao {
            Text((atual.loja ?? String(localized: "Talão")).uppercased())
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Text(data)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Tema.tintaSuave)
                .frame(maxWidth: .infinity)
            Picotado()
            if let itens = leitura?.itens, !itens.isEmpty {
                ForEach(itens) { item in
                    linhaDeTalao(item.nome, FormatadorDeMoeda.textoSimples(item.valor))
                }
                Picotado()
            }
            HStack {
                Text("TOTAL")
                Spacer()
                Text(FormatadorDeMoeda.textoSimples(atual.valor))
            }
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundStyle(Tema.tinta)
            .padding(.top, 2)
        }
        .accessibilityElement(children: .combine)
    }

    private func linhaDeTalao(_ nome: String, _ valor: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(nome)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(valor)
        }
        .font(.system(size: 12, design: .monospaced))
        .foregroundStyle(Tema.tinta)
    }

    // MARK: - Confirmar

    private var tituloDoReconhecimento: String {
        viewModel.origemDoRegisto == .manual ? String(localized: "A repetir. Confirma os detalhes.") : String(localized: "Confirma os detalhes.")
    }

    private var textoDoBotaoGuardar: String {
        if viewModel.origemDoRegisto == .talao { return String(localized: "Confirmar e guardar") }
        return proposta?.tipo == .receita ? String(localized: "Guardar receita") : String(localized: "Guardar despesa")
    }

    /// O cartão "Depois desta despesa": o limite da categoria depois de
    /// contar o valor proposto.
    @ViewBuilder
    private func depoisDaDespesa(_ atual: PropostaDeTransacao) -> some View {
        if atual.tipo == .despesa,
           let categoria = categorias.first(where: { $0.nome == atual.nomeDaCategoria }),
           let orcamento = categoria.limite(em: .now), orcamento > .zero {
            let calendario = Calendar.current
            let gastoAtual = transacoes
                .filter {
                    $0.tipo == .despesa
                        && $0.categoria?.persistentModelID == categoria.persistentModelID
                        && calendario.isDate($0.data, equalTo: .now, toGranularity: .month)
                }
                .reduce(Decimal.zero) { $0 + $1.valor }
            let depois = gastoAtual + atual.valor
            let restante = orcamento - depois

            VStack(alignment: .leading, spacing: 8) {
                Text("Depois desta despesa")
                    .font(Tema.fonte(13, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("\(categoria.nome.traduzido): \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoSimples(depois))) de \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoInteiroAgrupado(orcamento)))")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                Text(restante >= .zero
                    ? String(localized: "Ficam \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoSimples(restante))) disponíveis.")
                    : String(localized: "Passas o limite em \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoSimples(-restante))).")
                )
                    .font(Tema.fonte(13))
                    .foregroundStyle(restante >= .zero ? Tema.tintaSuave : Tema.negativo)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .cartao(Tema.bege)
        }
    }

    @ViewBuilder
    private var percebido: some View {
        if let atual = proposta {
            let ligacaoProposta = Binding(
                get: { proposta ?? atual },
                set: { proposta = $0 }
            )
            VStack(alignment: .leading, spacing: 14) {
                if !aReverVoz {
                    Label(tituloDoReconhecimento, systemImage: "checkmark.circle.fill")
                        .font(Tema.fonte(12, .medium))
                        .foregroundStyle(Tema.ouro)
                }

                VStack(alignment: .leading, spacing: 12) {
                    // Despesa ou receita: a frase decide, mas corrige-se aqui.
                    SeletorSegmentado(
                        opcoes: TipoTransacao.allCases,
                        escolhida: ligacaoProposta.tipo,
                        titulo: { $0 == .despesa ? String(localized: "Despesa") : String(localized: "Receita") },
                        altura: 34
                    )

                    TextField(
                        "Descrição",
                        text: ligacaoProposta.descricao,
                        prompt: Text("Descrição").foregroundStyle(Tema.placeholder)
                    )
                    .font(Tema.fonte(aReverVoz ? 21 : 17, .semibold))
                    .foregroundStyle(Tema.tinta)

                    TextField(
                        "Valor",
                        value: ligacaoProposta.valor,
                        format: .currency(code: Moeda.atual).locale(FormatadorDeMoeda.localidade)
                    )
                    .keyboardType(.decimalPad)
                    .font(Tema.fonte(aReverVoz ? 40 : 36, .medium))
                    .monospacedDigit()
                    .foregroundStyle(atual.tipo == .receita ? Tema.positivo : Tema.tinta)

                    Divider().overlay(Tema.separador)

                    linhaDeDetalhe(String(localized: "Categoria"), simbolo: "square.grid.2x2") {
                        SeletorDeFormulario(
                            titulo: "Categoria", selecao: ligacaoProposta.nomeDaCategoria,
                            texto: ligacaoProposta.nomeDaCategoria.wrappedValue?.traduzido ?? String(localized: "Sem categoria")
                        ) {
                            Text("Sem categoria").tag(String?.none)
                            ForEach(categorias) { categoria in
                                Text(categoria.nome.traduzido).tag(String?.some(categoria.nome))
                            }
                        }
                        .fixedSize()
                    }

                    linhaDeDetalhe(String(localized: "Data"), simbolo: "calendar") {
                        DatePicker("", selection: ligacaoProposta.data, displayedComponents: .date)
                            .labelsHidden()
                            .environment(\.locale, FormatadorDeMoeda.localidade)
                    }

                    linhaDeDetalhe(String(localized: "Conta"), simbolo: "creditcard") {
                        SeletorDeFormulario(titulo: "Conta", selecao: $contaEscolhida, texto: contaEscolhida?.nome ?? "") {
                            ForEach(contas) { conta in
                                Text(conta.nome).tag(Conta?.some(conta))
                            }
                        }
                        .fixedSize()
                    }
                }
                .padding(18)
                .cartao()

                depoisDaDespesa(atual)

                BotaoLume(titulo: textoDoBotaoGuardar, simbolo: "checkmark", acao: guardar)
                    .disabled(atual.valor <= .zero)

                if aReverVoz {
                    // Deitar fora a proposta e voltar ao microfone.
                    BotaoLume(titulo: "Voltar à gravação", estilo: .texto) { descartar() }
                        .frame(maxWidth: .infinity)
                } else {
                    HStack {
                        Text("Podes rever e corrigir tudo antes de guardar.")
                            .font(Tema.fonte(11))
                            .foregroundStyle(Tema.tintaSuave)
                        Spacer()
                        BotaoLume(titulo: "Descartar", estilo: .texto) { descartar() }
                    }
                }
            }
            .onAppear {
                if contaEscolhida == nil {
                    contaEscolhida = contas.first(where: \.principal) ?? contas.first
                }
            }
        }
    }

    // MARK: - Peças e ações

    /// Linha do cartão de detalhes: ícone + etiqueta à esquerda, o
    /// controlo de edição à direita.
    private func linhaDeDetalhe(
        _ titulo: String,
        simbolo: String,
        @ViewBuilder controlo: () -> some View
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: simbolo)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
            Text(titulo)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tintaSuave)
            Spacer()
            controlo()
        }
    }

    /// Toque no círculo: começa a ouvir, ou termina (e a análise arranca
    /// sozinha, no `onChange` de `aGravar`).
    private func alternarVoz() {
        if gravador.aGravar {
            gravador.parar()
            return
        }
        proposta = nil
        viewModel.proposta = nil
        viewModel.mensagemDeErro = nil
        viewModel.textoDeRegisto = ""
        gravador.limpar()
        Task { await gravador.alternar() }
    }

    private func abrirDefinicoes() {
        guard let endereco = URL(string: UIApplication.openSettingsURLString) else { return }
        abrirURL(endereco)
    }

    /// A câmara quando existe (e a app a pode usar); senão, a galeria.
    private func abrirCamara() {
        viewModel.mensagemDeErro = nil
        if CamaraDoTalao.disponivel {
            mostrarCamara = true
        } else {
            mostrarFototeca = true
        }
    }

    private func mostrarConfirmacao(anuncio: String, duracao: Double) {
        SomDoSistema.sucesso.tocar()
        AccessibilityNotification.Announcement(anuncio).post()
        // O primeiro registo feito: as boas-vindas já cumpriram.
        boasVindasFechadas = true
        withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) { mostrarGuardado = true }
        let marca = (viewModel.gravacoes, habituaisRegistados)
        Task {
            try? await Task.sleep(for: .seconds(duracao))
            // Só esconde se entretanto não se guardou outro.
            guard marca == (viewModel.gravacoes, habituaisRegistados) else { return }
            withAnimation(Tema.Movimento.ou(Tema.Movimento.suave, reduzir: reduzirMovimento)) { mostrarGuardado = false }
        }
    }

    // MARK: Compras habituais

    private var habituais: [ComprasHabituais.Habitual] {
        RegistoDeHabituais.calcular(transacoes)
    }

    /// O que se compra sempre igual, a um toque: regista logo, sem rever.
    @ViewBuilder
    private var comprasHabituais: some View {
        let lista = habituais
        if !lista.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                TituloDeSeccao(titulo: "Habituais")
                FilaDeChips {
                    ForEach(lista, id: \.chave) { habitual in
                        Button { registarHabitual(habitual) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Tema.ouro)
                                Text(habitual.titulo)
                                    .font(Tema.fonte(14, .medium))
                                    .foregroundStyle(Tema.tinta)
                                    .lineLimit(1)
                                Text(FormatadorDeMoeda.texto(habitual.valor))
                                    .font(Tema.fonte(14))
                                    .monospacedDigit()
                                    .foregroundStyle(Tema.tintaSuave)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(Tema.superficie, in: Capsule())
                            .overlay(Capsule().strokeBorder(Tema.separador, lineWidth: 1))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(EscalaAoTocar())
                        .accessibilityLabel("Registar \(habitual.titulo), \(FormatadorDeMoeda.texto(habitual.valor))")
                        .accessibilityHint("Fica guardado logo, com a data de agora")
                    }
                }
            }
        }
    }

    private func registarHabitual(_ habitual: ComprasHabituais.Habitual) {
        campoFocado = false
        let transacao = RegistoDeHabituais.registar(habitual, em: contexto)
        registadoComUmToque = transacao
        guardadoAgora = Guardado(de: transacao)
        habituaisRegistados += 1
    }

    private func desfazer(_ transacao: Transacao) {
        contexto.delete(transacao)
        try? contexto.save()
        registadoComUmToque = nil
        withAnimation(Tema.Movimento.ou(Tema.Movimento.suave, reduzir: reduzirMovimento)) { mostrarGuardado = false }
    }

    private func repetir(_ transacao: Transacao) {
        campoFocado = false
        contaDoRepetido = transacao.conta
        viewModel.repetir(transacao)
    }

    private func descartar() {
        proposta = nil
        viewModel.proposta = nil
        viewModel.mensagemDeErro = nil
    }

    private func interpretar(origem: OrigemTransacao = .texto) {
        campoFocado = false
        Task { await viewModel.interpretar(categorias: categorias, origem: origem) }
    }

    private func guardar() {
        guard let proposta else { return }
        // Recebeste dinheiro: propõe logo dividi-lo pelas categorias. Se o
        // mês já está dividido, é dinheiro extra — a Lumi reparte-o por cima
        // dos limites, sem desfazer a divisão do início do mês.
        if proposta.tipo == .receita, proposta.valor > .zero {
            let mesJaDividido = categorias.contains { ($0.orcamentoMensal ?? .zero) > .zero }
            if mesJaDividido, LojaDaLume.partilhada.pode(.lumi) {
                receitaParaALumi = ValorParaDividir(valor: proposta.valor)
            } else {
                receitaParaDividir = ValorParaDividir(valor: proposta.valor)
            }
        }
        let transacao = viewModel.confirmar(
            proposta,
            categorias: categorias,
            contas: contas,
            contexto: contexto,
            conta: contaEscolhida,
            recorrentes: recorrentes
        )
        self.proposta = nil
        contaEscolhida = nil
        guardadoAgora = Guardado(de: transacao)

        let regras = RegrasDeGarantia.atuais
        let valorMinimo = Decimal(string: valorMinimoDeGarantiaTexto, locale: Locale(identifier: "en_US_POSIX"))
            ?? regras.valorMinimoPorDefeito
        if transacao.tipo == .despesa, Garantias.deveSugerir(
            categoriaNome: transacao.categoria?.nome,
            valor: transacao.valor,
            valorMinimo: valorMinimo,
            categoriasSugeridas: regras.categoriasSugeridas
        ) {
            transacaoParaGarantia = transacao
        }
    }
}

/// O que acabou de ficar guardado, já em texto para a confirmação.
private struct Guardado: Equatable {
    let receita: Bool
    let titulo: String
    let valor: String
    /// "Restauração · 45% do limite", ou só a categoria (ou nada).
    let detalhe: String?

    @MainActor
    init(de transacao: Transacao) {
        receita = transacao.tipo == .receita
        titulo = transacao.loja ?? transacao.descricao
        let texto = FormatadorDeMoeda.texto(transacao.valor)
        valor = receita ? "+\(texto)" : "−\(texto)"

        guard let categoria = transacao.categoria else {
            detalhe = nil
            return
        }
        let nome = categoria.nome.traduzido
        // Numa despesa com limite, quanto do limite da categoria já foi —
        // a mesma conta do resumo da gravação.
        if !receita, let orcamento = categoria.limite(em: transacao.data), orcamento > .zero {
            let calendario = Calendar.current
            let gasto = (categoria.transacoes ?? [])
                .filter { $0.tipo == .despesa && calendario.isDate($0.data, equalTo: transacao.data, toGranularity: .month) }
                .reduce(Decimal.zero) { $0 + $1.valor }
            let percentagem = ((gasto / orcamento * 100) as NSDecimalNumber).intValue
            detalhe = String(localized: "\(nome) · \(percentagem)% do limite")
        } else {
            detalhe = nome
        }
    }
}

/// A confirmação depois de guardar: um cartão no fundo do ecrã com o
/// visto a saltar, "Despesa guardada", o que foi e quanto. Antes era uma
/// cápsula pequena em verde que passava despercebida.
private struct ConfirmacaoDeGuardado: View {
    let guardado: Guardado
    /// Só nos registos com um toque, que não passam por revisão.
    var aoDesfazer: (() -> Void)?
    @State private var visto = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Tema.ouro)
                .symbolEffect(.bounce, value: visto)
                .frame(width: 36, height: 36)
                .background(Tema.areia, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(guardado.receita ? String(localized: "Receita guardada") : String(localized: "Despesa guardada"))
                    .font(Tema.fonte(14, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text([guardado.titulo, guardado.detalhe].compactMap { $0 }.joined(separator: " · "))
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(guardado.valor)
                .font(Tema.fonte(15, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .lineLimit(1)
                .fixedSize()
            if let aoDesfazer {
                Button(action: aoDesfazer) {
                    Text("Desfazer")
                        .font(Tema.fonte(13, .semibold))
                        .foregroundStyle(Tema.ouro)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(Tema.areia, in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Capsule())
                }
                .buttonStyle(EscalaAoTocar())
            }
        }
        // Círculo de 36 (raio 18) num cartão de raio 24: 6 pt seria
        // concêntrico mas apertado; 12 deixa respirar sem desalinhar.
        .padding(12)
        .padding(.trailing, 6)
        .frame(maxWidth: .infinity)
        .cartao(raio: Tema.Raio.cartao)
        .onAppear { visto.toggle() }
    }
}

/// A câmara do sistema para fotografar o talão. Só se usa quando há
/// câmara e a app declara para que a usa (no simulador, vai-se à galeria).
struct CamaraDoTalao: UIViewControllerRepresentable {
    let aoFotografar: (Data) -> Void
    @Environment(\.dismiss) private var fechar

    static var disponivel: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
            && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controlador = UIImagePickerController()
        controlador.sourceType = .camera
        controlador.delegate = context.coordinator
        return controlador
    }

    func updateUIViewController(_ controlador: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordenador { Coordenador(pai: self) }

    final class Coordenador: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let pai: CamaraDoTalao

        init(pai: CamaraDoTalao) { self.pai = pai }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let imagem = info[.originalImage] as? UIImage,
               let dados = imagem.jpegData(compressionQuality: 0.85) {
                pai.aoFotografar(dados)
            }
            pai.fechar()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            pai.fechar()
        }
    }
}

/// Layout de fluxo para os chips de exemplo: encosta à esquerda e quebra linha.
struct FilaDeChips: Layout {
    var espaco: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let largura = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, alturaDaLinha: CGFloat = 0, maior: CGFloat = 0
        for subview in subviews {
            let tamanho = subview.sizeThatFits(.unspecified)
            if x + tamanho.width > largura, x > 0 {
                x = 0
                y += alturaDaLinha + espaco
                alturaDaLinha = 0
            }
            x += tamanho.width + espaco
            maior = max(maior, x - espaco)
            alturaDaLinha = max(alturaDaLinha, tamanho.height)
        }
        return CGSize(width: proposal.width ?? maior, height: y + alturaDaLinha)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, alturaDaLinha: CGFloat = 0
        for subview in subviews {
            let tamanho = subview.sizeThatFits(.unspecified)
            if x + tamanho.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += alturaDaLinha + espaco
                alturaDaLinha = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += tamanho.width + espaco
            alturaDaLinha = max(alturaDaLinha, tamanho.height)
        }
    }
}

/// O papel do talão: branco, borda inferior recortada e sombra leve.
private struct PapelDeTalao<Conteudo: View>: View {
    @ViewBuilder let conteudo: () -> Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            conteudo()
        }
        .foregroundStyle(Tema.tinta)
        .padding(.top, 20)
        .padding(.horizontal, 18)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.superficie, in: RoundedRectangle(cornerRadius: 2))
        .overlay(alignment: .bottom) {
            BordaDeTalao()
                .fill(Tema.bege)
                .frame(height: 7)
        }
        .compositingGroup()
        .shadow(color: Color(hex: "332E24").opacity(0.07), radius: 10, y: 10)
    }
}

/// Os traços picotados entre secções do talão.
private struct Picotado: View {
    var body: some View {
        Line()
            .stroke(Tema.separador, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .frame(height: 1)
            .padding(.vertical, 3)
    }
}

/// Antes da fotografia: um talão em branco, com linhas por preencher e o
/// botão da câmara ao centro — toca-se no papel para fotografar. Enquanto
/// o Vision lê, as linhas ganham cor e o rodapé diz "A ler o talão…".
/// Sem animações contínuas: só uma troca curta de estado.
private struct TalaoADigitalizar: View {
    let aLer: Bool

    private let larguras: [CGFloat] = [0.62, 0.48, 0.7, 0.4, 0.56]

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    /// O brilho só anima enquanto está a ler — não é uma animação contínua
    /// do ecrã parado, é o estado "a processar".
    @State private var brilho = false

    private var corDasLinhas: Color {
        aLer ? Tema.dourado.opacity(0.35) : Tema.bege
    }

    var body: some View {
        PapelDeTalao {
            Capsule().fill(corDasLinhas).frame(width: 110, height: 9)
                .frame(maxWidth: .infinity)
            Capsule().fill(corDasLinhas.opacity(0.7)).frame(width: 78, height: 6)
                .frame(maxWidth: .infinity)
            Picotado()
            VStack(spacing: 8) {
                ForEach(Array(larguras.enumerated()), id: \.offset) { _, largura in
                    HStack {
                        GeometryReader { geometria in
                            Capsule().fill(corDasLinhas)
                                .frame(width: geometria.size.width * largura, height: 6)
                        }
                        .frame(height: 6)
                        Capsule().fill(corDasLinhas).frame(width: 34, height: 6)
                    }
                    .padding(.vertical, 3)
                }
            }
            Picotado()
            HStack(spacing: 8) {
                Text(aLer ? String(localized: "A ler o talão…") : String(localized: "À espera do talão"))
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(aLer ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
                Spacer()
                if aLer {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .padding(.top, 2)
        }
        .overlay {
            // Um brilho dourado a percorrer as linhas enquanto lê.
            if aLer, !reduzirMovimento {
                GeometryReader { geometria in
                    LinearGradient(
                        colors: [.clear, Tema.dourado.opacity(0.5), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geometria.size.width * 0.4)
                    .offset(x: brilho ? geometria.size.width : -geometria.size.width * 0.4)
                }
                .allowsHitTesting(false)
            }
        }
        .clipped()
        .animation(.snappy(duration: 0.2), value: aLer)
        .onChange(of: aLer) { _, ativo in
            guard !reduzirMovimento else { return }
            if ativo {
                brilho = false
                withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                    brilho = true
                }
            } else {
                brilho = false
            }
        }
        .onAppear {
            guard aLer, !reduzirMovimento else { return }
            withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                brilho = true
            }
        }
    }
}

/// Linha horizontal para traços picotados.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// A borda inferior recortada do papel de talão — dentes triangulares.
private struct BordaDeTalao: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let largura: CGFloat = 12
        let dentes = Int((rect.width / largura).rounded(.up))
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for dente in 0..<dentes {
            let x0 = rect.minX + CGFloat(dente) * largura
            path.addLine(to: CGPoint(x: x0 + largura / 2, y: rect.minY))
            path.addLine(to: CGPoint(x: min(x0 + largura, rect.maxX), y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

/// A onda de voz: 19 barras douradas de 5 pt (raio 3, intervalo 6, até
/// 55 pt). Mexem-se sempre um pouco, para se ver que está a ouvir, e
/// crescem com o volume real da voz.
private struct BarrasDeVoz: View {
    /// O nível da voz, de 0 a 1.
    let nivel: Double

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @State private var suave: Double = 0

    var body: some View {
        TimelineView(.animation(paused: reduzirMovimento)) { contextoDeTempo in
            let tempo = contextoDeTempo.date.timeIntervalSinceReferenceDate
            HStack(spacing: 6) {
                ForEach(0..<19, id: \.self) { indice in
                    let fase = tempo * 5 + Double(indice) * 0.9
                    // Mais altas ao centro, como uma voz.
                    let centro = 1 - abs(Double(indice) - 9) / 12
                    let forma = (0.35 + 0.65 * abs(sin(Double(indice) * 1.7))) * centro
                    let respirar = 0.12 + 0.88 * min(1, suave * 1.6)
                    let altura = 6 + 49 * abs(sin(fase)) * forma * respirar
                    RoundedRectangle(cornerRadius: 3)
                        .fill(LinearGradient(colors: [Tema.dourado, Tema.douradoEscuro], startPoint: .top, endPoint: .bottom))
                        .frame(width: 5, height: altura)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .onChange(of: nivel) { _, novo in
            withAnimation(.easeOut(duration: 0.12)) { suave = novo }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Texto") {
    RegistarView(modo: .constant(.texto))
        .modelContainer(ContentorDeDados.emMemoria())
}

#Preview("Voz") {
    RegistarView(modo: .constant(.voz))
        .modelContainer(ContentorDeDados.emMemoria())
}

#Preview("Talão") {
    RegistarView(modo: .constant(.talao))
        .modelContainer(ContentorDeDados.emMemoria())
}

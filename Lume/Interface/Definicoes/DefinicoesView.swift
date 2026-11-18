import Charts
import PhotosUI
import SwiftUI
import WidgetKit
import SwiftData
import UniformTypeIdentifiers
import UserNotifications
import AuthenticationServices

extension UTType {
    static let lumeCopiaDeSeguranca = UTType(exportedAs: "com.vitoriafonseca.lume.copia")
}

/// O ficheiro `.lume` exportado — só embrulha os bytes já prontos de
/// `GestorDeCopiaDeSeguranca.exportar`, para o `fileExporter` os poder gravar.
struct CopiaDeSegurancaDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.lumeCopiaDeSeguranca, .json]

    var dados: Data

    init(dados: Data) { self.dados = dados }

    init(configuration: ReadConfiguration) throws {
        dados = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: dados)
    }
}

/// O Perfil (separador "Perfil"): cartão de perfil com o estado do iCloud,
/// as definições em dois grupos — "O teu dinheiro" e "Preferências" — e a
/// nota de privacidade.
struct DefinicoesView: View {
    @Environment(\.modelContext) private var contexto
    @Query private var documentos: [Documento]
    @Query private var definicoes: [DefinicoesDoMes]
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    @Query private var garantias: [Garantia]

    /// O valor por omissão ("O teu nome") vem das versões antigas e conta
    /// como vazio: nunca se mostra como se fosse um nome.
    @AppStorage("nomeDePerfil") private var nomeDePerfil = DefinicoesView.nomePorOmissao
    /// Vazio = sem foto; guardada já pequena e compacta (ver `EditarPerfilView`).
    @AppStorage("fotoDePerfil") private var fotoDePerfilData = Data()
    @State private var aEditarPerfil = false
    @State private var verPlus = false
    /// Posto pela RaizView: leva ao separador dos Documentos.
    @Environment(\.abrirDocumentos) private var abrirDocumentos
    /// O Keychain não avisa quando muda: relê-se ao voltar ao Perfil.
    @State private var temChaveClaude = InteligenciaView.temChave
    @State private var monitorDoICloud = MonitorDoICloud.partilhado
    @State private var loja = LojaDaLume.partilhada
    @State private var sessaoApple = SessaoApple.partilhada
    @AppStorage(Moeda.chave, store: UserDefaults(suiteName: Moeda.grupo)) private var codigoDaMoeda = ""
    @AppStorage("bloqueioAtivo") private var bloqueioAtivo = false
    @AppStorage(NotificadorDoDia.chaveDaPreferencia) private var avisoDiario = true
    @AppStorage("recebeuPagamentoApplePay") private var recebeuPagamentoApplePay = false
    @AppStorage(RegistarAlertaIntent.chaveDoPrimeiro) private var recebeuAlertaDoBanco = false

    static let nomePorOmissao = "O teu nome"

    /// Posto a verdadeiro pela RaizView quando o botão "Definir rendimento"
    /// do Resumo manda abrir diretamente a página do rendimento.
    var abrirRendimento: Binding<Bool> = .constant(false)
    /// O Perfil abre por cima do Resumo (pelo avatar): fecha-se com o ×.
    var aoFechar: (() -> Void)?

    private var nome: String? {
        let limpo = nomeDePerfil.trimmingCharacters(in: .whitespaces)
        return limpo.isEmpty || limpo == Self.nomePorOmissao ? nil : limpo
    }

    private var rendimentoDoMes: Decimal? {
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        let mes = calendario.component(.month, from: .now)
        return definicoes.first { $0.ano == ano && $0.mes == mes }?.rendimentoEsperado
    }

    #if DEBUG
    /// Capturas: `-abrir lume://perfil -perfilContas` abre as contas.
    @State private var abrirContas = CommandLine.arguments.contains("-perfilContas")
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
                    // Em folha, o × segue a regra das folhas da app: à
                    // esquerda, concêntrico com o canto (`Tema.topoDaFolha`).
                    CabecalhoDeEcra(legenda: "Perfil", titulo: "O teu espaço", aoVoltar: aoFechar, simboloDeVoltar: "xmark")

                    perfil
                        .entrada(0)

                    // "Assinatura" por cima, para a legenda não repetir a linha.
                    grupo("Assinatura") {
                        // O Plus abre sempre em folha, como em toda a app.
                        linhaDeAcao("Lume Plus", valor: loja.temPlus ? String(localized: "Ativo") : String(localized: "Conhecer"), acao: { verPlus = true }) {
                            iconeEmOuro("IconePerfil-plus")
                        }
                    }
                    .entrada(1)

                    grupo("O teu dinheiro") {
                        linhaDeNavegacao(
                            "Rendimento do mês",
                            icone: "IconePerfil-rendimento",
                            valor: rendimentoDoMes.flatMap { $0 > .zero ? FormatadorDeMoeda.texto($0) : nil } ?? String(localized: "Por definir")
                        ) {
                            RendimentoView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Contas e carteiras", icone: "IconePerfil-contas", valor: contas.count == 1 ? String(localized: "1 conta") : String(localized: "\(contas.count) contas")) {
                            ContasECarteirasView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Categorias", icone: "IconePerfil-categorias", valor: categorias.count == 1 ? String(localized: "1 categoria") : String(localized: "\(categorias.count) categorias")) {
                            CategoriasView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Contas fixas", icone: "IconePerfil-fixas", valor: recorrentes.isEmpty ? String(localized: "Nenhuma") : recorrentes.count == 1 ? String(localized: "1 ativa") : String(localized: "\(recorrentes.count) ativas")) {
                            RecorrentesView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Garantias", icone: "IconeGarantias", valor: garantias.isEmpty ? String(localized: "Nenhuma") : garantias.count == 1 ? String(localized: "1 guardada") : String(localized: "\(garantias.count) guardadas")) {
                            GarantiasView()
                        }
                        separadorDeLinha
                        linhaDosDocumentos
                    }
                    .entrada(2)

                    grupo("Preferências") {
                        linhaDeNavegacao("Tema", icone: "IconePerfil-tema", valor: Tema.paleta.nome) {
                            TemasView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Moeda", icone: "IconePerfil-moeda", valor: "\(Moeda.nome(codigoDaMoeda.isEmpty ? Moeda.atual : codigoDaMoeda)) · \(codigoDaMoeda.isEmpty ? Moeda.atual : codigoDaMoeda)") {
                            MoedaView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Notificações", icone: "IconePerfil-notificacoes", valor: avisoDiario || recorrentes.contains(where: \.ativa) ? String(localized: "Ativas") : String(localized: "Desligadas")) {
                            NotificacoesView()
                        }
                        separadorDeLinha
                        // Honesto: sem chave, tudo corre no iPhone.
                        linhaDeNavegacao("Inteligência", icone: "IconePerfil-inteligencia", valor: temChaveClaude ? "Claude" : String(localized: "No iPhone")) {
                            InteligenciaView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Dados", icone: "IconePerfil-dados", valor: "") {
                            DadosView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Botão de Ação", icone: "IconePerfil-botaoDeAcao", valor: "") {
                            BotaoDeAcaoView()
                        }
                        separadorDeLinha
                        linhaDeNavegacao("Registo automático", icone: "IconePerfil-registoAutomatico", valor: recebeuPagamentoApplePay || recebeuAlertaDoBanco ? String(localized: "Ativo") : String(localized: "Por configurar")) {
                            RegistoAutomaticoView()
                        }
                    }
                    .entrada(3)

                    grupo("Privacidade") {
                        linhaDeNavegacao("Bloqueio", icone: "IconePerfil-bloqueio", valor: bloqueioAtivo ? String(localized: "Ativo") : String(localized: "Desativado")) {
                            PrivacidadeView()
                        }
                    }
                    .entrada(4)

                    // A ajuda era uma ligação de 13 pt no rodapé, fácil de
                    // falhar; agora é uma linha como as outras.
                    grupo("Apoio") {
                        linhaDeNavegacao("Ajuda e apoio", icone: "IconePerfil-ajuda", valor: "") {
                            AjudaView()
                        }
                    }
                    .entrada(5)

                    notaDePrivacidade
                        .entrada(6)

                    Text("Lume · \(EstadoDoICloud.versao(Bundle.main.infoDictionary ?? [:]))")
                        .font(Tema.fonte(11))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, aoFechar == nil ? 4 : Tema.topoDaFolha)
                .padding(.bottom, 24)
            }
            .background(Tema.fundo)
            // O título dá nome ao voltar do sistema nas sub-páginas.
            .navigationTitle("Perfil")
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { temChaveClaude = InteligenciaView.temChave }
            .navigationDestination(isPresented: abrirRendimento) {
                RendimentoView()
            }
            #if DEBUG
            .navigationDestination(isPresented: $abrirContas) { ContasECarteirasView() }
            #endif
        }
        .sheet(isPresented: $aEditarPerfil) {
            EditarPerfilView(nomeDePerfil: $nomeDePerfil, fotoDePerfilData: $fotoDePerfilData)
        }
        .sheet(isPresented: $verPlus) { AssinaturaView() }
    }

    /// O banco de documentos vive aqui, no Perfil, junto ao resto do teu dinheiro.
    private var linhaDosDocumentos: some View {
        let valor = documentos.isEmpty ? String(localized: "Nenhum") : documentos.count == 1 ? String(localized: "1 guardado") : String(localized: "\(documentos.count) guardados")
        return linhaDeNavegacao("Documentos", icone: "IconeDocumentos", valor: valor) {
            DocumentosView(naPilha: true)
        }
    }

    // MARK: - Perfil e iCloud

    private var fotoDePerfil: UIImage? {
        fotoDePerfilData.isEmpty ? nil : UIImage(data: fotoDePerfilData)
    }

    /// O cartão de perfil: foto ou avatar, nome (ou o convite para o
    /// adicionar) e a linha do iCloud. O cartão inteiro é o botão — o
    /// chevron diz isso, em vez de um lápis dourado solto a parecer ligação.
    private var perfil: some View {
        Button {
            aEditarPerfil = true
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    avatar
                    VStack(alignment: .leading, spacing: 3) {
                        if let nome {
                            Text(nome)
                                .font(Tema.fonte(20, .semibold))
                                .foregroundStyle(Tema.tinta)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(sessaoApple.iniciada ? "Sessão iniciada com a Apple" : "Editar nome e foto")
                                .font(Tema.fonte(13))
                                .foregroundStyle(Tema.tintaSuave)
                        } else {
                            // Estado vazio: um convite, não um nome a fingir.
                            Text("Adicionar o teu nome")
                                .font(Tema.fonte(17, .semibold))
                                .foregroundStyle(Tema.tinta)
                            Text("E uma foto, se quiseres.")
                                .font(Tema.fonte(13))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tema.placeholder)
                        .accessibilityHidden(true)
                }

                Divider().overlay(Tema.separador)

                // O estado do iCloud informa, não alarma: sem iCloud os
                // dados continuam seguros no iPhone — por isso nada de
                // vermelho, só o ícone em castanho quando há algo a saber.
                let icloud = monitorDoICloud.descricao
                HStack(spacing: 8) {
                    Image(systemName: icloud.simbolo)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(icloud.aviso ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
                        .contentTransition(.symbolEffect(.replace))
                    Text(icloud.texto)
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .lineLimit(2)
                        .contentTransition(.opacity)
                }
                .animation(Tema.Movimento.suave, value: icloud)
                .onAppear { monitorDoICloud.comecar() }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao()
            .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
        }
        .buttonStyle(EscalaAoTocar())
        .accessibilityLabel(nome.map { String(localized: "\($0). Alterar o nome") } ?? String(localized: "Adicionar o teu nome"))
    }

    @ViewBuilder
    private var avatar: some View {
        if let fotoDePerfil {
            Image(uiImage: fotoDePerfil)
                .resizable()
                .scaledToFill()
                .frame(width: 54, height: 54)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else if let nome {
            AvatarDeIniciais(texto: nome, lado: 54, fundo: Tema.areia)
        } else {
            Image(systemName: "person.fill")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Tema.tintaSuave)
                .frame(width: 54, height: 54)
                .background(Tema.bege, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)
        }
    }

    /// Privacidade em cinza-pedra, com o cadeado de ouro.
    private var notaDePrivacidade: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Os teus dados são teus.")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("No teu iPhone e no teu iCloud. Sem servidores.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Ilustracao(tipo: .cadeado, escala: 0.42)
        }
        .padding(.leading, 18)
        .padding(.vertical, 8)
        .padding(.trailing, 6)
        .cartao(Tema.bege)
        .accessibilityElement(children: .combine)
    }

    /// Hairline entre linhas do mesmo grupo, alinhada com o texto (depois do
    /// ícone), como nas listas do sistema — sem ela, as linhas colavam.
    private var separadorDeLinha: some View {
        Rectangle()
            .fill(Tema.separador)
            .frame(height: 0.5)
            .padding(.leading, 40)
    }

    /// Um grupo de definições: legenda por cima e as linhas num cartão.
    private func grupo(_ titulo: String, @ViewBuilder linhas: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Legenda(titulo)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                linhas()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .cartao()
        }
    }

    private func linhaDeNavegacao(
        _ titulo: LocalizedStringKey,
        icone: String,
        valor: String,
        @ViewBuilder destino: @escaping () -> some View
    ) -> some View {
        linha(titulo, valor: valor, destino: destino) { iconeEmOuro(icone) }
    }

    /// O ícone em ouro polido (render 3D), discreto: 28 pt.
    private func iconeEmOuro(_ nome: String) -> some View {
        Image(nome)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 28, height: 28)
            .shadow(color: Tema.sombraDoOuro.opacity(0.15), radius: 1.5, y: 1)
    }

    private func linha(
        _ titulo: LocalizedStringKey,
        valor: String,
        @ViewBuilder destino: @escaping () -> some View,
        @ViewBuilder icone: () -> some View
    ) -> some View {
        NavigationLink {
            destino()
        } label: {
            conteudoDaLinha(titulo, valor: valor, icone: icone)
        }
        .buttonStyle(LinhaQueAfunda())
    }

    /// Uma linha com o mesmo aspeto, mas que faz uma ação em vez de empurrar
    /// uma página (o Plus abre em folha; os Documentos mudam de separador).
    private func linhaDeAcao(
        _ titulo: LocalizedStringKey,
        valor: String,
        acao: @escaping () -> Void,
        @ViewBuilder icone: () -> some View
    ) -> some View {
        Button(action: acao) {
            conteudoDaLinha(titulo, valor: valor, icone: icone)
        }
        .buttonStyle(LinhaQueAfunda())
    }

    private func conteudoDaLinha(
        _ titulo: LocalizedStringKey,
        valor: String,
        @ViewBuilder icone: () -> some View
    ) -> some View {
        HStack(spacing: 12) {
            icone()
                .accessibilityHidden(true)
            Text(titulo)
                .font(Tema.fonte(15, .medium))
                .foregroundStyle(Tema.tinta)
                .lineLimit(1)
                .layoutPriority(1)
            Spacer(minLength: 8)
            if !valor.isEmpty {
                Text(valor)
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineLimit(1)
                    .contentTransition(.opacity)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tema.placeholder)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// O toque numa linha de definições: escurece de leve enquanto se carrega,
/// como as listas do sistema — o `.plain` não dava sinal nenhum.
private struct LinhaQueAfunda: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(Tema.Movimento.rapido, value: configuration.isPressed)
    }
}

// MARK: - Estrutura comum das sub-páginas

/// Sub-página do Perfil: o cabeçalho padrão e o fundo da app. Empurrada
/// pela pilha do Perfil, usa o voltar do sistema; apresentada numa folha,
/// recebe `aoFechar` e mostra o botão de fechar.
/// Foto e nome, numa só folha — em vez do alerta só de texto que havia antes.
private struct EditarPerfilView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var nomeDePerfil: String
    @Binding var fotoDePerfilData: Data

    @State private var nomeEmEdicao: String
    @State private var itemEscolhido: PhotosPickerItem?
    @State private var sessao = SessaoApple.partilhada
    @State private var confirmarTerminar = false
    @Environment(\.colorScheme) private var esquema

    init(nomeDePerfil: Binding<String>, fotoDePerfilData: Binding<Data>) {
        self._nomeDePerfil = nomeDePerfil
        self._fotoDePerfilData = fotoDePerfilData
        let atual = nomeDePerfil.wrappedValue
        self.nomeEmEdicao = atual == DefinicoesView.nomePorOmissao ? "" : atual
    }

    private var foto: UIImage? {
        fotoDePerfilData.isEmpty ? nil : UIImage(data: fotoDePerfilData)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                CabecalhoDeEcra(legenda: "Perfil", titulo: "Nome e foto", aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")

                VStack(spacing: 12) {
                    PhotosPicker(selection: $itemEscolhido, matching: .images) {
                        ZStack(alignment: .bottomTrailing) {
                            Group {
                                if let foto {
                                    Image(uiImage: foto)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    Circle()
                                        .fill(Tema.areia)
                                        .overlay {
                                            Image(systemName: "person.fill")
                                                .font(.system(size: 36))
                                                .foregroundStyle(Tema.tintaSuave)
                                        }
                                }
                            }
                            .frame(width: 104, height: 104)
                            .clipShape(Circle())
                            .transition(.opacity)

                            Image(systemName: "camera.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Tema.superficie)
                                .frame(width: 32, height: 32)
                                .background(Tema.douradoEscuro, in: Circle())
                                .overlay(Circle().strokeBorder(Tema.fundo, lineWidth: 3))
                        }
                    }
                    .buttonStyle(EscalaAoTocar())
                    .accessibilityLabel(foto == nil ? "Escolher foto de perfil" : "Mudar foto de perfil")

                    if foto != nil {
                        Button("Remover foto", role: .destructive) {
                            withAnimation(Tema.Movimento.suave) { fotoDePerfilData = Data() }
                        }
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.negativo)
                        .frame(minHeight: 44)
                        .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity)
                .animation(Tema.Movimento.suave, value: fotoDePerfilData)

                VStack(alignment: .leading, spacing: 6) {
                    Legenda("Nome")
                    TextField(text: $nomeEmEdicao, prompt: Text("O teu nome").foregroundStyle(Tema.placeholder)) {
                        Text("Nome")
                    }
                    .font(Tema.fonte(17, .medium))
                    .foregroundStyle(Tema.tinta)
                    .textContentType(.givenName)
                    .submitLabel(.done)
                    .onSubmit(guardar)
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(Tema.bege, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
                    Text("É assim que a Lume e a Lumi te tratam.")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }

                BotaoLume(titulo: "Guardar", simbolo: "checkmark", acao: guardar)

                contaApple
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Tema.fundo)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task(id: itemEscolhido) {
            guard let itemEscolhido,
                  let dados = try? await itemEscolhido.loadTransferable(type: Data.self),
                  let imagem = UIImage(data: dados)
            else { return }
            fotoDePerfilData = Self.comprimida(imagem)
        }
    }

    /// "Iniciar sessão com a Apple": opcional, só traz o nome e o email,
    /// e fica neste iPhone (`SessaoApple`).
    @ViewBuilder
    private var contaApple: some View {
        VStack(alignment: .leading, spacing: 10) {
            Legenda("Conta")
            if sessao.iniciada {
                HStack(spacing: 12) {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Tema.tinta)
                        .frame(width: 36, height: 36)
                        .background(Tema.bege, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sessão iniciada com a Apple")
                            .font(Tema.fonte(15, .semibold))
                            .foregroundStyle(Tema.tinta)
                        if let email = sessao.email {
                            Text(verbatim: email)
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer(minLength: 8)
                    Button("Terminar") { confirmarTerminar = true }
                        .font(Tema.fonte(14, .semibold))
                        .foregroundStyle(Tema.castanho)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Tema.superficie, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
                .confirmationDialog("Terminar a sessão com a Apple?", isPresented: $confirmarTerminar, titleVisibility: .visible) {
                    Button("Terminar sessão", role: .destructive) { withAnimation(Tema.Movimento.suave) { sessao.terminar() } }
                } message: {
                    Text("Os teus dados, o nome e a foto ficam como estão.")
                }
            } else {
                SignInWithAppleButton(.signIn) { pedido in
                    pedido.requestedScopes = [.fullName, .email]
                } onCompletion: { resultado in
                    if let nome = sessao.concluir(resultado), nomeEmEdicao.trimmingCharacters(in: .whitespaces).isEmpty {
                        nomeEmEdicao = nome
                        guardar()
                    }
                }
                .signInWithAppleButtonStyle(esquema == .dark ? .white : .black)
                .frame(height: 50)
                .clipShape(RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
                Text("Opcional. Só serve para trazer o teu nome; fica neste iPhone.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .padding(.top, 8)
    }

    private func guardar() {
        let limpo = nomeEmEdicao.trimmingCharacters(in: .whitespacesAndNewlines)
        nomeDePerfil = limpo.isEmpty ? DefinicoesView.nomePorOmissao : limpo
        dismiss()
    }

    /// 300 pt no lado maior, JPEG a 80% — chega de sobra para um avatar e
    /// mantém o UserDefaults leve.
    private static func comprimida(_ imagem: UIImage) -> Data {
        let alvo: CGFloat = 300
        let escala = min(alvo / imagem.size.width, alvo / imagem.size.height, 1)
        let novoTamanho = CGSize(width: imagem.size.width * escala, height: imagem.size.height * escala)
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        let imagemRedimensionada = UIGraphicsImageRenderer(size: novoTamanho, format: formato).image { _ in
            imagem.draw(in: CGRect(origin: .zero, size: novoTamanho))
        }
        return imagemRedimensionada.jpegData(compressionQuality: 0.8) ?? Data()
    }
}

private struct PaginaDePerfil<Conteudo: View>: View {
    let legenda: String
    let titulo: String
    var aoFechar: (() -> Void)?
    /// O "ⓘ" do canto: como funciona a página, gestos e pormenores.
    var explicacao: BotaoDeExplicacao?
    @ViewBuilder let conteudo: () -> Conteudo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: legenda, titulo: titulo, aoVoltar: aoFechar, simboloDeVoltar: "xmark") {
                    if let explicacao { explicacao }
                }
                conteudo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, aoFechar == nil ? 4 : Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .scrollDismissesKeyboard(.interactively)
        .toolbarBackground(Tema.fundo, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .tint(Tema.douradoEscuro)
    }
}

// MARK: - Rendimento do mês

/// O rendimento esperado do mês corrente: é daqui que sai o disponível e
/// o valor por dia do Resumo.
private struct RendimentoView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Query private var definicoes: [DefinicoesDoMes]

    private var definicoesDoMes: DefinicoesDoMes? {
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        let mes = calendario.component(.month, from: .now)
        return definicoes.first { $0.ano == ano && $0.mes == mes }
    }

    /// Sem `@Attribute(.unique)` (CloudKit), procura-se antes de inserir.
    private func garantirDefinicoes() {
        guard definicoesDoMes == nil else { return }
        let calendario = Calendar.current
        contexto.insert(DefinicoesDoMes(
            ano: calendario.component(.year, from: .now),
            mes: calendario.component(.month, from: .now)
        ))
        try? contexto.save()
    }

    var body: some View {
        PaginaDePerfil(
            legenda: Date.now.formatted(.dateTime.month(.wide).year().locale(FormatadorDeMoeda.localidade)).uppercased(),
            titulo: "Rendimento do mês",
            explicacao: BotaoDeExplicacao(titulo: "Rendimento do mês", pontos: [
                PontoDeExplicacao("banknote", "O que contar", "O que esperas receber este mês: salário, bolsa ou mesada."),
                PontoDeExplicacao("chart.bar", "Limites por categoria", "Continuam no Planear, em \"Editar limites\"."),
            ])
        ) {
            if let selecionadas = definicoesDoMes {
                cartao(selecionadas)
            }

            BotaoLume(titulo: "Guardar rendimento") {
                try? contexto.save()
                dismiss()
            }

        }
        .onAppear { garantirDefinicoes() }
    }

    private func cartao(_ selecionadas: DefinicoesDoMes) -> some View {
        @Bindable var selecionadas = selecionadas
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Legenda("Quanto vais receber")
                // Zero conta como vazio: mostra-se o marcador "0,00 €" em
                // cinzento, não um valor de zero.
                CampoDeEurosEscrito(
                    titulo: "Rendimento do mês",
                    valor: Binding<Decimal?>(
                        get: { selecionadas.rendimentoEsperado > .zero ? selecionadas.rendimentoEsperado : nil },
                        set: { selecionadas.rendimentoEsperado = $0 ?? .zero }
                    ),
                    prompt: Text(verbatim: FormatadorDeMoeda.texto(0)).foregroundStyle(Tema.placeholder)
                )
                    .font(Tema.fonte(31, .medium))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tinta)
                Text("É a base do teu disponível e do valor por dia.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Ilustracao(tipo: .carteira, escala: 0.45)
        }
        .padding(16)
        .cartaoCafe()
    }
}

// MARK: - Contas e carteiras

private struct ContasECarteirasView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @State private var mostrarNovaConta = false
    @State private var contaAMudar: Conta?
    @State private var contaAEliminar: Conta?

    var body: some View {
        PaginaDePerfil(legenda: "O teu dinheiro", titulo: "Contas e carteiras", explicacao: BotaoDeExplicacao(titulo: "Contas e carteiras", pontos: [
            PontoDeExplicacao("creditcard", "Mudar o design", "Toca num cartão para escolher o desenho."),
            PontoDeExplicacao("star", "Conta principal", "Toca numa conta da lista para a tornares principal: é a conta usada nos novos registos."),
            PontoDeExplicacao("hand.tap", "Eliminar", "Mantém o dedo numa conta. Os movimentos já registados ficam."),
        ])) {
            // Tocar no cartão (ou em "Mudar o design") escolhe o desenho.
            CarrosselDeContas(aoEditar: { contaAMudar = $0 })
                .padding(.horizontal, -Tema.margemDoEcra)

            // O resumo de cada conta (recebido, gasto, movimentos) vive no
            // ecrã Contas; aqui gere-se a lista.
            NavigationLink {
                ContasView()
            } label: {
                HStack {
                    Text("Ver resumo e movimentos das contas")
                        .font(Tema.fonte(15, .medium))
                        .textoDourado()
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Tema.placeholder)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 50)
                .cartao()
            }
            .buttonStyle(LinhaQueAfunda())

            VStack(spacing: 0) {
                ForEach(contas) { conta in
                    Button {
                        tornarPrincipal(conta)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(conta.nome)
                                        .font(Tema.fonte(15, .medium))
                                        .foregroundStyle(Tema.tinta)
                                    if conta.principal {
                                        Image(systemName: "star.fill")
                                            .font(Tema.fonte(11))
                                            .foregroundStyle(Tema.dourado)
                                            .transition(.scale.combined(with: .opacity))
                                            .accessibilityLabel("Conta principal")
                                    }
                                }
                                Text(conta.tipo.nome)
                                    .font(Tema.fonte(13))
                                    .foregroundStyle(Tema.tintaSuave)
                            }
                            Spacer()
                            Text(FormatadorDeMoeda.texto(conta.saldoAtual))
                                .font(Tema.fonte(15))
                                .monospacedDigit()
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(LinhaQueAfunda())
                    .accessibilityHint(conta.principal ? "" : String(localized: "Toca para a tornar principal"))
                    .contextMenu {
                        Button("Mudar design do cartão", systemImage: "creditcard") { contaAMudar = conta }
                        Button("Eliminar conta", systemImage: "trash", role: .destructive) { contaAEliminar = conta }
                    }
                    Divider().overlay(Tema.separador)
                }
            }

            BotaoLume(titulo: "Adicionar conta", simbolo: "plus", estilo: .secundario) { mostrarNovaConta = true }

        }
        // Contas novas ou eliminadas entram e saem com mola.
        .animation(Tema.Movimento.mola, value: contas.count)
        .sensoryFeedback(.selection, trigger: contas.first(where: \.principal)?.persistentModelID)
        .confirmationDialog(
            "Eliminar \(contaAEliminar?.nome ?? "")?",
            isPresented: Binding(get: { contaAEliminar != nil }, set: { if !$0 { contaAEliminar = nil } }),
            titleVisibility: .visible
        ) {
            Button("Eliminar conta", role: .destructive) {
                if let conta = contaAEliminar {
                    withAnimation(Tema.Movimento.mola) { contexto.delete(conta) }
                    try? contexto.save()
                }
                contaAEliminar = nil
            }
        } message: {
            Text("Os movimentos já registados ficam, mas deixam de estar ligados a esta conta.")
        }
        .sheet(isPresented: $mostrarNovaConta) { FormularioDeConta() }
        #if DEBUG
        .task { if CommandLine.arguments.contains("-novaConta") { mostrarNovaConta = true } }
        #endif
        .sheet(item: $contaAMudar) { MudarDesenhoView(conta: $0) }
    }

    /// Só pode haver uma principal — o toque move a estrela.
    private func tornarPrincipal(_ conta: Conta) {
        withAnimation(Tema.Movimento.rapido) {
            for outra in contas {
                outra.principal = outra.persistentModelID == conta.persistentModelID
            }
        }
        try? contexto.save()
    }
}

// MARK: - Categorias

private struct CategoriasView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @State private var mostrarNovaCategoria = false
    @State private var categoriaAEliminar: Categoria?

    var body: some View {
        PaginaDePerfil(legenda: "O teu dinheiro", titulo: "Categorias", explicacao: BotaoDeExplicacao(titulo: "Categorias", pontos: [
            PontoDeExplicacao("gauge.with.needle", "O valor à direita", "É o limite mensal. Edita-o no Planear, em \"Editar limites\"."),
            PontoDeExplicacao("doc.text", "O selo do IRS", "Diz como a categoria conta nas deduções."),
            PontoDeExplicacao("hand.tap", "Eliminar", "Mantém o dedo numa categoria."),
        ])) {
            VStack(spacing: 0) {
                ForEach(categorias) { categoria in
                    HStack {
                        // Categorias são "coisas": ícone 3D, como no resto da app.
                        HStack(spacing: 12) {
                            IconeDeCategoria(categoria: categoria, lado: 32)
                            Text(categoria.nome.traduzido)
                                .font(Tema.fonte(15))
                                .foregroundStyle(Tema.tinta)
                        }
                        Spacer()
                        MenuDeDeducao(categoria: categoria)
                        Text(categoria.orcamentoMensal.map(FormatadorDeMoeda.texto) ?? "—")
                            .font(Tema.fonte(15))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    .padding(.vertical, 12)
                    .contextMenu {
                        Button("Eliminar categoria", systemImage: "trash", role: .destructive) { categoriaAEliminar = categoria }
                    }
                    Divider().overlay(Tema.separador)
                }
            }

            BotaoLume(titulo: "Adicionar categoria", simbolo: "plus", estilo: .secundario) { mostrarNovaCategoria = true }

        }
        .animation(Tema.Movimento.mola, value: categorias.count)
        .confirmationDialog(
            "Eliminar \(categoriaAEliminar?.nome.traduzido ?? "")?",
            isPresented: Binding(get: { categoriaAEliminar != nil }, set: { if !$0 { categoriaAEliminar = nil } }),
            titleVisibility: .visible
        ) {
            Button("Eliminar categoria", role: .destructive) {
                if let categoria = categoriaAEliminar {
                    withAnimation(Tema.Movimento.mola) { contexto.delete(categoria) }
                    try? contexto.save()
                }
                categoriaAEliminar = nil
            }
        } message: {
            Text("Os movimentos desta categoria ficam, mas sem categoria.")
        }
        .sheet(isPresented: $mostrarNovaCategoria) {
            FormularioDeCategoria(proximaOrdem: categorias.count)
        }
    }
}

/// "Conta no IRS como": um selo pequeno que abre a escolha.
private struct MenuDeDeducao: View {
    @Environment(\.modelContext) private var contexto
    let categoria: Categoria

    var body: some View {
        Menu {
            Picker("Conta no IRS como", selection: Binding(
                get: { categoria.deducao },
                set: { categoria.deducao = $0; try? contexto.save() }
            )) {
                Text("Não conta no IRS").tag(TipoDeDeducao?.none)
                ForEach(TipoDeDeducao.allCases) { tipo in
                    Label(tipo.titulo, systemImage: tipo.simbolo).tag(TipoDeDeducao?.some(tipo))
                }
            }
        } label: {
            HStack(spacing: 4) {
                if let tipo = categoria.deducao {
                    Image(systemName: tipo.simbolo).font(.system(size: 9, weight: .semibold))
                }
                Text("IRS")
            }
                .font(Tema.fonte(11, .semibold))
                .foregroundStyle(categoria.deducao == nil ? Tema.tintaFosca : Tema.castanho)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Tema.bege, in: Capsule())
                // O selo é pequeno; o alvo do toque não.
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Conta no IRS como")
    }
}

// MARK: - Contas fixas

struct RecorrentesView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var transacoes: [Transacao]
    @Query private var sugestoesIgnoradas: [SugestaoDeRecorrenteIgnorada]
    @State private var mostrarNovaRecorrente = false
    @State private var recorrenteAEliminar: Recorrente?

    private var custoAnualTotal: Decimal {
        recorrentes.filter(\.ativa).reduce(.zero) { $0 + AnaliseDeRecorrentes.custoAnual($1.valor) }
    }

    private var sugestoes: [AnaliseDeRecorrentes.Sugestao] {
        let calendario = Calendar.current
        let pagamentos = transacoes.compactMap { transacao -> AnaliseDeRecorrentes.Pagamento? in
            guard transacao.tipo == .despesa, transacao.recorrente == nil,
                  let loja = transacao.loja, !loja.isEmpty else { return nil }
            let componentes = calendario.dateComponents([.year, .month], from: transacao.data)
            guard let ano = componentes.year, let mes = componentes.month else { return nil }
            return AnaliseDeRecorrentes.Pagamento(nome: loja, valor: transacao.valor, mes: mes, ano: ano)
        }
        return AnaliseDeRecorrentes.sugerirNovasRecorrentes(
            pagamentos: pagamentos,
            nomesExistentes: Set(recorrentes.map(\.nome)),
            nomesIgnorados: Set(sugestoesIgnoradas.map(\.nome))
        )
    }

    var body: some View {
        PaginaDePerfil(legenda: "O teu dinheiro", titulo: "Contas fixas", explicacao: BotaoDeExplicacao(titulo: "Contas fixas", pontos: [
            PontoDeExplicacao("calendar", "Descontadas ao mês inteiro", "As contas fixas ativas saem logo do cálculo do número diário."),
            PontoDeExplicacao("bell", "Aviso na véspera", "A Lume lembra-te um dia antes de cada pagamento."),
            PontoDeExplicacao("hand.tap", "Eliminar", "Mantém o dedo numa linha. Os pagamentos já registados ficam."),
        ])) {
            if custoAnualTotal > .zero {
                VStack(alignment: .leading, spacing: 4) {
                    Legenda("Por ano, nas ativas")
                    Text(FormatadorDeMoeda.texto(custoAnualTotal))
                        .font(Tema.fonte(26, .semibold))
                        .foregroundStyle(Tema.tinta)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .cartaoCafe()
            }

            VStack(spacing: 0) {
                ForEach(recorrentes) { recorrente in
                    LinhaDeRecorrenteEditavel(recorrente: recorrente)
                        .contextMenu {
                            Button("Eliminar conta fixa", systemImage: "trash", role: .destructive) { recorrenteAEliminar = recorrente }
                        }
                    Divider().overlay(Tema.separador)
                }
            }

            if recorrentes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ainda não tens contas fixas")
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("Renda, ginásio, subscrições…")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                }
            }

            BotaoLume(titulo: "Adicionar conta fixa", simbolo: "plus", estilo: .secundario) { mostrarNovaRecorrente = true }

            if !sugestoes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Legenda("Talvez também sejam fixas")
                    ForEach(sugestoes, id: \.nome) { sugestao in
                        linhaDeSugestao(sugestao)
                            .transition(.cartao)
                    }
                }
            }
        }
        .animation(Tema.Movimento.mola, value: recorrentes.count)
        .animation(Tema.Movimento.mola, value: sugestoes.map(\.nome))
        .confirmationDialog(
            "Eliminar \(recorrenteAEliminar?.nome ?? "")?",
            isPresented: Binding(get: { recorrenteAEliminar != nil }, set: { if !$0 { recorrenteAEliminar = nil } }),
            titleVisibility: .visible
        ) {
            Button("Eliminar conta fixa", role: .destructive) {
                if let recorrente = recorrenteAEliminar {
                    withAnimation(Tema.Movimento.mola) { contexto.delete(recorrente) }
                    try? contexto.save()
                }
                recorrenteAEliminar = nil
            }
        } message: {
            Text("Os pagamentos já registados ficam. Se só a pausaste, desliga-a em vez de a eliminar.")
        }
        .sheet(isPresented: $mostrarNovaRecorrente) {
            FormularioDeRecorrente(categorias: categorias)
        }
    }

    private func linhaDeSugestao(_ sugestao: AnaliseDeRecorrentes.Sugestao) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pagaste \(sugestao.nome) com um valor parecido em 3 meses seguidos — \(FormatadorDeMoeda.texto(sugestao.valorMedio))/mês.")
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tinta)
            HStack(spacing: 10) {
                BotaoLume(titulo: "Tornar fixa", simbolo: "plus", estilo: .secundario) {
                    let diaDoMes = transacoes
                        .filter { $0.loja == sugestao.nome }
                        .sorted { $0.data > $1.data }
                        .first
                        .map { Calendar.current.component(.day, from: $0.data) } ?? 1
                    contexto.insert(Recorrente(nome: sugestao.nome, valor: sugestao.valorMedio, diaDoMes: diaDoMes))
                    try? contexto.save()
                }
                BotaoLume(titulo: "Ignorar", simbolo: "xmark", estilo: .texto) {
                    contexto.insert(SugestaoDeRecorrenteIgnorada(nome: sugestao.nome))
                    try? contexto.save()
                }
            }
        }
        .padding(16)
        .cartao()
    }
}

// MARK: - Notificações, aparência e moeda

private struct NotificacoesView: View {
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    @Environment(\.openURL) private var openURL
    /// A app só pergunta aqui (ou nas boas-vindas): ao abrir, nunca.
    @State private var estado: UNAuthorizationStatus?
    @AppStorage(NotificadorDoDia.chaveDaPreferencia) private var avisoDiario = true

    var body: some View {
        PaginaDePerfil(legenda: "Preferências", titulo: "Notificações") {
            switch estado {
            case .notDetermined:
                BotaoLume(titulo: String(localized: "Ativar notificações"), simbolo: "bell") {
                    Task {
                        _ = await UNUserNotificationCenter.current().pedirAutorizacao()
                        estado = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                    }
                }
            case .denied:
                BotaoLume(titulo: String(localized: "Abrir as Definições do iPhone"), simbolo: "gear", estilo: .secundario) {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            default:
                EmptyView()
            }

            VStack(alignment: .leading, spacing: 6) {
                Label {
                    Text("Um lembrete na altura certa.")
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                } icon: {
                    Image(systemName: "bell")
                        .font(Tema.fonte(13))
                        .textoDourado()
                }
                Text("Quanto podes gastar, todas as manhãs. E um aviso na véspera de cada conta fixa ativa.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cartao(Tema.bege)

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quanto podes gastar hoje")
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tinta)
                        Text("Todas as manhãs, às 8h.")
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    Spacer()
                    Toggle("Quanto podes gastar hoje", isOn: $avisoDiario)
                        .labelsHidden()
                        .tint(Tema.dourado)
                }
                .padding(.vertical, 12)
            }
            .padding(.horizontal, 16)
            .cartao()

            VStack(spacing: 0) {
                ForEach(recorrentes.filter(\.ativa)) { recorrente in
                    HStack {
                        Text(recorrente.nome)
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tinta)
                        Spacer()
                        Text("véspera do dia \(recorrente.diaDoMes)")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    .padding(.vertical, 12)
                    Divider().overlay(Tema.separador)
                }
            }

            if !recorrentes.contains(where: \.ativa) {
                Text("Sem contas fixas ativas.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            }

            NotaDeRodape("As autorizações geres nas Definições do iPhone.", simbolo: "gear")
        }
        .task { estado = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
    }
}

private struct BotaoDeAcaoView: View {
    var body: some View {
        PaginaDePerfil(legenda: "Preferências", titulo: "Botão de Ação") {
            VStack(alignment: .leading, spacing: 6) {
                Label {
                    Text("Fala assim que carregas.")
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                } icon: {
                    Image(systemName: "button.programmable")
                        .font(Tema.fonte(13))
                        .textoDourado()
                }
                Text("Abre a Lume já a ouvir.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cartao(Tema.bege)

            VStack(alignment: .leading, spacing: 14) {
                passo(numero: 1, texto: "Abre Definições → Botão de Ação.")
                passo(numero: 2, texto: "Desliza até à opção \"Atalho\".")
                passo(numero: 3, texto: "Escolhe \"Registar por voz\" na lista.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .cartao()

            NotaDeRodape("iPhone 15 Pro e seguintes. Sem Botão de Ação, diz \"Ei Siri, registar por voz no Lume\".")
        }
    }

    private func passo(numero: Int, texto: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(numero)")
                .font(Tema.fonte(13, .semibold))
                .foregroundStyle(Tema.ouro)
                .frame(width: 18)
            Text(texto)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tinta)
        }
        .padding(.vertical, 10)
    }
}

private struct RegistoAutomaticoView: View {
    @Environment(\.modelContext) private var contexto
    @Query private var cartoes: [CartaoDaCarteira]
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @State private var importarExtrato = false

    var body: some View {
        PaginaDePerfil(legenda: "Preferências", titulo: "Registo automático") {
            GuiaDoApplePay { importarExtrato = true }
                .sheet(isPresented: $importarExtrato) { ImportarExtratoView() }
            GuiaDosAlertas()

            if !cartoes.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Legenda("Cartões associados")
                        .padding(.top, 4)
                        .padding(.bottom, 8)
                    ForEach(cartoes) { cartao in
                        linhaDoCartao(cartao)
                        if cartao.persistentModelID != cartoes.last?.persistentModelID {
                            Divider().overlay(Tema.separador)
                        }
                    }
                }
            }
        }
    }

    private func linhaDoCartao(_ cartao: CartaoDaCarteira) -> some View {
        HStack {
            Text(cartao.nomeDoCartao)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tinta)
                .lineLimit(1)
            Spacer(minLength: 8)
            Menu {
                Picker("Conta", selection: Binding(
                    get: { cartao.conta },
                    set: { cartao.conta = $0; try? contexto.save() }
                )) {
                    Text("Nenhuma").tag(Conta?.none)
                    ForEach(contas) { conta in
                        Text(conta.nome).tag(Conta?.some(conta))
                    }
                }
            } label: {
                Text(cartao.conta?.nome ?? String(localized: "Escolher"))
                    .font(Tema.fonte(13, .medium))
                    .textoDourado()
            }
        }
        .padding(.vertical, 10)
    }
}

/// Duas folhas num só ecrã: primeiro cria-se o código, depois confirma-se
/// — só fica guardado (e ativo) se as duas vezes baterem certo.
private struct DefinirCodigoView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var codigoAtivo: Bool

    @State private var primeiroCodigo: String?
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    var body: some View {
        VStack(spacing: 0) {
            CabecalhoDeEcra(legenda: "Bloqueio", titulo: "Código da Lume", aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, Tema.topoDaFolha)

            Spacer()
            if let primeiroCodigo {
                TecladoDeCodigo(titulo: String(localized: "Confirma o código")) { segundo in
                    guard segundo == primeiroCodigo else { return false }
                    CofreDeChaves.guardar(segundo, para: CofreDeChaves.contaCodigoDeBloqueio)
                    codigoAtivo = true
                    dismiss()
                    return true
                }
                .id("confirmar")
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            } else {
                TecladoDeCodigo(titulo: String(localized: "Cria um código de 4 dígitos")) { codigo in
                    primeiroCodigo = codigo
                    return true
                }
                .id("criar")
                .transition(.opacity)
            }
            Spacer()
        }
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: primeiroCodigo)
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
    }
}

private struct PrivacidadeView: View {
    @AppStorage("bloqueioAtivo") private var bloqueioAtivo = false
    @AppStorage("bloqueioApos") private var bloqueioAposRaw = AtrasoDoBloqueio.imediato.rawValue
    @AppStorage("esconderValoresNoWidget") private var esconderValoresNoWidget = false
    @AppStorage("codigoDeBloqueioAtivo") private var codigoAtivo = false
    @AppStorage("preferirCodigo") private var preferirCodigo = false
    @State private var mostrarDefinirCodigo = false
    @State private var confirmarRemoverCodigo = false

    private var atraso: Binding<AtrasoDoBloqueio> {
        Binding(
            get: { AtrasoDoBloqueio(rawValue: bloqueioAposRaw) ?? .imediato },
            set: { bloqueioAposRaw = $0.rawValue }
        )
    }

    var body: some View {
        PaginaDePerfil(legenda: "Privacidade", titulo: "Bloqueio", explicacao: BotaoDeExplicacao(titulo: "Bloqueio", pontos: [
            PontoDeExplicacao("faceid", "Sempre que voltas", "A Lume pede Face ID ou o código do iPhone."),
            PontoDeExplicacao("lock", "Código próprio", "Com um código da Lume definido, é ele a reserva do Face ID, não o código do iPhone."),
            PontoDeExplicacao("mic", "Siri e Atalhos", "O registo continua a funcionar com a Lume bloqueada. Abrir a app pede sempre autenticação."),
        ])) {
            VStack(alignment: .leading, spacing: 6) {
                Label {
                    Text("A tua identidade, só tua.")
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                } icon: {
                    Image(systemName: "faceid")
                        .font(Tema.fonte(13))
                        .textoDourado()
                }
                Text("Face ID sempre que voltas à app.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cartao(Tema.bege)

            VStack(spacing: 0) {
                HStack {
                    Text("Bloquear a Lume")
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                    Spacer()
                    Toggle("Bloquear a Lume", isOn: $bloqueioAtivo)
                        .labelsHidden()
                        .tint(Tema.dourado)
                }
                .padding(.vertical, 12)

                if bloqueioAtivo {
                    Divider().overlay(Tema.separador)
                    VStack(alignment: .leading, spacing: 10) {
                        Legenda("Pedir outra vez")
                            .padding(.top, 12)
                        // O seletor da Lume, igual ao dos outros ecrãs.
                        SeletorSegmentado(opcoes: AtrasoDoBloqueio.allCases, escolhida: atraso, titulo: \.nomeCurto)
                            .accessibilityValue(atraso.wrappedValue.nome)
                            .padding(.bottom, 14)
                    }
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 16)
            .cartao()

            if bloqueioAtivo {
                VStack(spacing: 0) {
                    Button { mostrarDefinirCodigo = true } label: {
                        HStack {
                            Text("Código da Lume")
                                .font(Tema.fonte(15))
                                .foregroundStyle(Tema.tinta)
                            Spacer()
                            Text(codigoAtivo ? String(localized: "Definido") : String(localized: "Por definir"))
                                .font(Tema.fonte(13))
                                .foregroundStyle(Tema.tintaSuave)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tema.placeholder)
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(LinhaQueAfunda())

                    if codigoAtivo {
                        Divider().overlay(Tema.separador)
                        HStack {
                            Text("Preferir código a Face ID")
                                .font(Tema.fonte(15))
                                .foregroundStyle(Tema.tinta)
                            Spacer()
                            Toggle("Preferir código a Face ID", isOn: $preferirCodigo)
                                .labelsHidden()
                                .tint(Tema.dourado)
                        }
                        .padding(.vertical, 12)

                        Divider().overlay(Tema.separador)
                        Button("Remover código", role: .destructive) { confirmarRemoverCodigo = true }
                            .font(Tema.fonte(15, .medium))
                            .foregroundStyle(Tema.negativo)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                }
                .padding(.horizontal, 16)
                .cartao()
                .transition(.cartao)
                .confirmationDialog("Remover o código da Lume?", isPresented: $confirmarRemoverCodigo, titleVisibility: .visible) {
                    Button("Remover código", role: .destructive) {
                        CofreDeChaves.apagar(CofreDeChaves.contaCodigoDeBloqueio)
                        codigoAtivo = false
                        preferirCodigo = false
                    }
                } message: {
                    Text("A reserva do Face ID volta a ser o código do iPhone.")
                }
                .sheet(isPresented: $mostrarDefinirCodigo) {
                    DefinirCodigoView(codigoAtivo: $codigoAtivo)
                }

            }

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Esconder valores")
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tinta)
                        Text("No widget e no ecrã bloqueado.")
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    Spacer()
                    Toggle("Esconder valores", isOn: $esconderValoresNoWidget)
                        .labelsHidden()
                        .tint(Tema.dourado)
                }
                .padding(.vertical, 12)
            }
            .padding(.horizontal, 16)
            .cartao()
        }
        .animation(Tema.Movimento.mola, value: bloqueioAtivo)
        .animation(Tema.Movimento.mola, value: codigoAtivo)
        .sensoryFeedback(.success, trigger: codigoAtivo) { _, novo in novo }
    }
}

private struct MoedaView: View {
    @AppStorage(Moeda.chave, store: UserDefaults(suiteName: Moeda.grupo)) private var escolhido = ""
    @State private var pesquisa = ""

    private var daRegiao: String { Moeda.codigo(escolhido: nil, localidade: .current) }

    /// As comuns primeiro; com pesquisa, todas as do sistema.
    private var codigos: [String] {
        let termo = pesquisa.trimmingCharacters(in: .whitespaces)
        guard !termo.isEmpty else { return Moeda.comuns.filter { $0 != daRegiao } }
        return Locale.commonISOCurrencyCodes.filter {
            $0.localizedCaseInsensitiveContains(termo) || Moeda.nome($0).localizedCaseInsensitiveContains(termo)
        }
    }

    var body: some View {
        PaginaDePerfil(legenda: "Preferências", titulo: "Moeda") {
            // A pesquisa vem antes da lista: estava no fim, depois de
            // dezasseis moedas, onde ninguém a procurava.
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Tema.placeholder)
                    .accessibilityHidden(true)
                TextField(text: $pesquisa, prompt: Text("Procurar moeda").foregroundStyle(Tema.placeholder)) {
                    Text("Procurar moeda")
                }
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Tema.bege, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))

            VStack(spacing: 0) {
                linha(nil, titulo: String(localized: "Da região · \(Moeda.nome(daRegiao))"), detalhe: Moeda.simbolo(daRegiao))
                ForEach(codigos, id: \.self) { codigo in
                    Divider().overlay(Tema.separador)
                    linha(codigo, titulo: Moeda.nome(codigo), detalhe: "\(codigo) · \(Moeda.simbolo(codigo))")
                }
            }

            NotaDeRodape("Só muda o símbolo, não converte valores. Formato da região: \(FormatadorDeMoeda.texto(1092.9)).")
        }
        .onChange(of: escolhido) {
            // O widget escreve com a moeda na próxima vez que desenhar.
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func linha(_ codigo: String?, titulo: String, detalhe: String) -> some View {
        let selecionada = (codigo ?? "") == escolhido
        return Button {
            escolhido = codigo ?? ""
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: titulo)
                    .font(Tema.fonte(15, selecionada ? .semibold : .regular))
                    .foregroundStyle(Tema.tinta)
                Spacer(minLength: 8)
                Text(verbatim: detalhe)
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Tema.douradoEscuro)
                    .opacity(selecionada ? 1 : 0)
                    .scaleEffect(selecionada ? 1 : 0.6)
                    .animation(Tema.Movimento.rapido, value: selecionada)
            }
            .padding(.vertical, 12)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(LinhaQueAfunda())
        .sensoryFeedback(.selection, trigger: selecionada) { _, novo in novo }
        .accessibilityAddTraits(selecionada ? .isSelected : [])
    }
}

// MARK: - Inteligência (Claude) e dados

/// Onde a Lume pensa: no iPhone por omissão; com uma chave da Anthropic,
/// o Claude passa a interpretar os registos e liga o "Vale a pena?".
///
/// Também se abre do "Vale a pena?", numa folha (`aoFechar`).
struct InteligenciaView: View {
    var aoFechar: (() -> Void)?

    @State private var chaveClaude = CofreDeChaves.ler(CofreDeChaves.contaClaude) ?? ""

    /// Se há uma chave do Claude guardada no Keychain.
    static var temChave: Bool { AcessoAoClaude.disponivel }

    private var comChave: Bool {
        !chaveClaude.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// O Claude está disponível: com chave própria ou pelo Lume Plus.
    private var claudeLigado: Bool { comChave || AcessoAoClaude.disponivel }
    private var claudeViaPlus: Bool { !comChave && AcessoAoClaude.chave() == AcessoAoClaude.marcaDoPlus }

    var body: some View {
        PaginaDePerfil(legenda: "Preferências", titulo: "Inteligência", aoFechar: aoFechar) {
            estado

            VStack(alignment: .leading, spacing: 8) {
                Legenda("Chave da Anthropic (opcional)")
                SecureField(text: $chaveClaude, prompt: Text("sk-ant-…").foregroundStyle(Tema.placeholder)) {
                    Text("Chave da Anthropic")
                }
                .font(Tema.fonte(15))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.password)
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Tema.superficie, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
                .overlay(
                    RoundedRectangle(cornerRadius: Tema.Raio.campo)
                        .strokeBorder(Tema.separador, lineWidth: 1)
                )
                .onChange(of: chaveClaude) {
                    // Guardar texto vazio equivale a apagar do Keychain.
                    CofreDeChaves.guardar(
                        chaveClaude.trimmingCharacters(in: .whitespacesAndNewlines),
                        para: CofreDeChaves.contaClaude
                    )
                }
                NotaDeRodape("Cria-a em console.anthropic.com. Fica no Keychain deste iPhone e só sai nos pedidos ao Claude.", simbolo: "key")
            }

            VStack(alignment: .leading, spacing: 0) {
                linha("iphone", "Registos por texto, voz e talão", "No iPhone. Com a chave, percebe frases mais difíceis.")
                Divider().overlay(Tema.separador)
                linha("checkmark.seal", "\"Vale a pena?\"", "Precisa da chave: procura preços e opiniões na internet.")
                Divider().overlay(Tema.separador)
                linha("function", "As contas do mês", "Feitas sempre pela app, nunca por um modelo.")
            }
            .padding(.horizontal, 16)
            .cartao()

            if comChave, aoFechar != nil {
                BotaoLume(titulo: "Feito", simbolo: "checkmark") { aoFechar?() }
            }
        }
    }

    /// O que está ligado agora, em palavras simples.
    private var estado: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: claudeLigado ? "sparkles" : "iphone")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Tema.ouro)
                .frame(width: 36, height: 36)
                .background(Tema.superficie, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(claudeLigado ? String(localized: "Análise inteligente ligada") : String(localized: "Tudo no teu iPhone"))
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(claudeViaPlus
                    ? String(localized: "Incluído no Lume Plus: não precisas de chave. Se o Claude falhar, a Lume usa o iPhone.")
                    : claudeLigado
                    ? String(localized: "Se o Claude falhar, a Lume usa o iPhone.")
                    : String(localized: "Nada sai do iPhone."))
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao(Tema.bege)
        .accessibilityElement(children: .combine)
    }

    private func linha(_ simbolo: String, _ titulo: LocalizedStringKey, _ texto: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: simbolo)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Tema.tintaSuave)
                .frame(width: 20)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(titulo)
                    .font(Tema.fonte(14, .medium))
                    .foregroundStyle(Tema.tinta)
                Text(texto)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

private struct DadosView: View {
    @Environment(\.modelContext) private var contexto
    @State private var confirmarApagarMovimentos = false
    @State private var confirmarReposicao = false
    @State private var confirmarDadosDeTeste = false
    @State private var dadosDeTesteCarregados = false

    @State private var documentoDeExportacao = CopiaDeSegurancaDocument(dados: Data())
    @State private var mostrarExportador = false
    @State private var erroDeExportacao: String?
    @State private var mostrarImportador = false
    @State private var dadosParaImportar: Data?
    @State private var confirmarImportacao = false
    @State private var erroDeImportacao: String?
    @State private var importacaoConcluida = false
    @State private var protegerCopia = false
    @State private var palavraPasseDaCopia = ""
    @State private var pedirPalavraPasse = false
    @State private var palavraPasseParaAbrir = ""
    @State private var copiaCifradaPorAbrir: Data?
    /// Confirmação depois de apagar ou repor — sem ela, nada dizia que tinha corrido bem.
    @State private var apagado: String?

    var body: some View {
        PaginaDePerfil(legenda: "Preferências", titulo: "Dados") {
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Proteger com palavra-passe", isOn: $protegerCopia.animation())
                    .font(Tema.fonte(15))
                    .tint(Tema.castanho)
                if protegerCopia {
                    SecureField("Palavra-passe (mínimo 6 caracteres)", text: $palavraPasseDaCopia)
                        .font(Tema.fonte(15))
                        .textContentType(.newPassword)
                        .transition(.deslizarDeCima)
                }
                BotaoLume(titulo: "Exportar cópia de segurança", simbolo: "square.and.arrow.up", estilo: .secundario) {
                    exportar()
                }
                .disabled(protegerCopia && palavraPasseDaCopia.count < 6)
                BotaoLume(titulo: "Importar cópia de segurança", simbolo: "square.and.arrow.down", estilo: .secundario) {
                    mostrarImportador = true
                }
                // Sucesso em castanho com o visto (sem verde, como no resto
                // da app); erros em vermelho suave, a dizer o que falhou.
                if importacaoConcluida {
                    Label("Importação concluída.", systemImage: "checkmark.circle.fill")
                        .font(Tema.fonte(13, .medium))
                        .foregroundStyle(Tema.castanho)
                        .transition(.deslizarDeCima)
                }
                if let erroDeExportacao {
                    Label(erroDeExportacao, systemImage: "exclamationmark.circle")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.negativo)
                        .transition(.deslizarDeCima)
                }
                if let erroDeImportacao {
                    Label(erroDeImportacao, systemImage: "exclamationmark.circle")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.negativo)
                        .transition(.deslizarDeCima)
                }
                NotaDeRodape(protegerCopia
                    ? "Sem a palavra-passe ninguém abre a cópia, nem a Lume. Se a perderes, a cópia perde-se."
                    : "Um ficheiro .lume com todos os teus dados. Importar substitui os atuais.", simbolo: protegerCopia ? "lock" : "doc")
            }

            #if DEBUG && targetEnvironment(simulator)
            // Para experimentar a app cheia: três meses de movimentos,
            // categorias com limites, contas, contas fixas e objetivos.
            VStack(alignment: .leading, spacing: 8) {
                BotaoLume(titulo: "Carregar dados de teste", simbolo: "wand.and.stars", estilo: .secundario) {
                    confirmarDadosDeTeste = true
                }
                Text(dadosDeTesteCarregados
                    ? String(localized: "Dados de teste carregados. Vê o Resumo.")
                    : String(localized: "Substitui tudo por três meses de exemplo."))
                    .font(Tema.fonte(12, dadosDeTesteCarregados ? .medium : .regular))
                    .foregroundStyle(dadosDeTesteCarregados ? AnyShapeStyle(Tema.castanho) : AnyShapeStyle(Tema.tintaSuave))
                    .contentTransition(.opacity)
            }
            #endif

            VStack(spacing: 10) {
                BotaoLume(titulo: "Apagar todos os movimentos", simbolo: "trash", estilo: .destrutivo) {
                    confirmarApagarMovimentos = true
                }
                BotaoLume(titulo: "Repor a app", simbolo: "arrow.counterclockwise", estilo: .destrutivo) {
                    confirmarReposicao = true
                }
            }

            if let apagado {
                Label(apagado, systemImage: "checkmark.circle.fill")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.castanho)
                    .transition(.deslizarDeCima)
            }
        }
        .animation(Tema.Movimento.mola, value: importacaoConcluida)
        .animation(Tema.Movimento.mola, value: erroDeExportacao)
        .animation(Tema.Movimento.mola, value: erroDeImportacao)
        .animation(Tema.Movimento.suave, value: dadosDeTesteCarregados)
        .animation(Tema.Movimento.mola, value: apagado)
        .sensoryFeedback(.success, trigger: apagado) { _, novo in novo != nil }
        .sensoryFeedback(.success, trigger: importacaoConcluida) { _, novo in novo }
        .sensoryFeedback(.success, trigger: dadosDeTesteCarregados) { _, novo in novo }
        .sensoryFeedback(.error, trigger: erroDeImportacao) { _, novo in novo != nil }
        .confirmationDialog("Apagar todos os movimentos?", isPresented: $confirmarApagarMovimentos, titleVisibility: .visible) {
            Button("Apagar movimentos", role: .destructive, action: apagarMovimentos)
        } message: {
            Text("As contas, categorias e recorrentes ficam.")
        }
        .confirmationDialog("Carregar dados de teste?", isPresented: $confirmarDadosDeTeste, titleVisibility: .visible) {
            Button("Substituir pelos dados de teste", role: .destructive) {
                DadosDeExemplo.recarregar(em: contexto)
                dadosDeTesteCarregados = true
            }
        } message: {
            Text("Os teus dados atuais são apagados e trocados por dados de exemplo.")
        }
        .confirmationDialog("Repor a app?", isPresented: $confirmarReposicao, titleVisibility: .visible) {
            Button("Apagar tudo", role: .destructive, action: reporApp)
        } message: {
            Text("Apaga movimentos, contas fixas, categorias, contas, objetivos, dívidas, conversas com a Lumi, respostas dos questionários e definições dos meses. Não há volta a dar.")
        }
        .confirmationDialog("Importar esta cópia de segurança?", isPresented: $confirmarImportacao, titleVisibility: .visible) {
            Button("Substituir tudo", role: .destructive, action: importar)
        } message: {
            Text("Os dados atuais são apagados e trocados pelos do ficheiro. Não há volta a dar.")
        }
        .alert("Esta cópia tem palavra-passe", isPresented: $pedirPalavraPasse) {
            SecureField("Palavra-passe", text: $palavraPasseParaAbrir)
            Button("Abrir", action: abrirCopiaCifrada)
            Button("Cancelar", role: .cancel) {
                copiaCifradaPorAbrir = nil
                palavraPasseParaAbrir = ""
            }
        } message: {
            Text("Escreve a palavra-passe que usaste ao exportar.")
        }
        .fileExporter(
            isPresented: $mostrarExportador,
            document: documentoDeExportacao,
            contentType: .lumeCopiaDeSeguranca,
            defaultFilename: "Lume-\(Date.now.formatted(.iso8601.year().month().day()))"
        ) { resultado in
            if case .failure(let erro) = resultado { erroDeExportacao = String(localized: "Não foi possível exportar: \(erro.localizedDescription)") }
        }
        .fileImporter(isPresented: $mostrarImportador, allowedContentTypes: [.lumeCopiaDeSeguranca, .json]) { resultado in
            switch resultado {
            case .success(let url):
                let acedeu = url.startAccessingSecurityScopedResource()
                defer { if acedeu { url.stopAccessingSecurityScopedResource() } }
                do {
                    let lidos = try Data(contentsOf: url)
                    erroDeImportacao = nil
                    if CifraDaCopia.estaCifrada(lidos) {
                        copiaCifradaPorAbrir = lidos
                        pedirPalavraPasse = true
                    } else {
                        dadosParaImportar = lidos
                        confirmarImportacao = true
                    }
                } catch {
                    erroDeImportacao = String(localized: "Não foi possível ler o ficheiro: \(error.localizedDescription)")
                }
            case .failure(let erro):
                erroDeImportacao = String(localized: "Não foi possível abrir o ficheiro: \(erro.localizedDescription)")
            }
        }
    }

    private func exportar() {
        erroDeExportacao = nil
        do {
            var dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
            if protegerCopia { dados = try CifraDaCopia.cifrar(dados, palavraPasse: palavraPasseDaCopia) }
            documentoDeExportacao = CopiaDeSegurancaDocument(dados: dados)
            mostrarExportador = true
        } catch {
            erroDeExportacao = String(localized: "Não foi possível preparar a cópia: \(error.localizedDescription)")
        }
    }

    private func abrirCopiaCifrada() {
        guard let cifrada = copiaCifradaPorAbrir else { return }
        defer { palavraPasseParaAbrir = "" }
        do {
            dadosParaImportar = try CifraDaCopia.decifrar(cifrada, palavraPasse: palavraPasseParaAbrir)
            copiaCifradaPorAbrir = nil
            confirmarImportacao = true
        } catch CifraDaCopia.Erro.palavraPasseErrada {
            erroDeImportacao = String(localized: "Palavra-passe errada. Escolhe o ficheiro outra vez para tentar de novo.")
        } catch {
            erroDeImportacao = String(localized: "Não foi possível importar: o ficheiro pode estar corrompido ou ser de uma versão mais recente da Lume.")
        }
    }

    private func importar() {
        guard let dadosParaImportar else { return }
        erroDeImportacao = nil
        importacaoConcluida = false
        do {
            try GestorDeCopiaDeSeguranca.importar(dadosParaImportar, para: contexto)
            importacaoConcluida = true
        } catch {
            erroDeImportacao = String(localized: "Não foi possível importar: o ficheiro pode estar corrompido ou ser de uma versão mais recente da Lume.")
        }
    }

    private func apagarMovimentos() {
        try? contexto.delete(model: Transacao.self)
        try? contexto.save()
        apagado = String(localized: "Movimentos apagados.")
    }

    private func reporApp() {
        try? contexto.delete(model: Transacao.self)
        try? contexto.delete(model: ReforcoDaMeta.self)
        try? contexto.delete(model: ReforcoDoLimite.self)
        try? contexto.delete(model: Documento.self)
        try? contexto.delete(model: PastaDeDocumentos.self)
        try? contexto.delete(model: Meta.self)
        try? contexto.delete(model: Recorrente.self)
        try? contexto.delete(model: Categoria.self)
        try? contexto.delete(model: Conta.self)
        try? contexto.delete(model: DefinicoesDoMes.self)
        try? contexto.delete(model: ConsultaDeCompra.self)
        try? contexto.delete(model: CartaoDaCarteira.self)
        try? contexto.delete(model: SugestaoDeRecorrenteIgnorada.self)
        try? contexto.delete(model: Garantia.self)
        try? contexto.delete(model: PerfilFinanceiro.self)
        try? contexto.delete(model: EstadoDeVerificacao.self)
        try? contexto.delete(model: Divida.self)
        try? contexto.save()
        // O que fica fora da base de dados: as conversas com a Lumi e as
        // respostas do "Dividir à minha medida".
        ConversaDaLumi.partilhada.apagarTudo()
        UserDefaults.standard.removeObject(forKey: RespostasDaDivisao.chave)
        UserDefaults.standard.removeObject(forKey: "descobrirAbriuQuestionario")
        // Uma app reposta é uma instalação nova: volta a mostrar as boas-vindas
        // (o ecrã de marca e os passos de configuração) e pede o nome outra vez.
        UserDefaults.standard.removeObject(forKey: "nomeDePerfil")
        UserDefaults.standard.removeObject(forKey: "fotoDePerfil")
        UserDefaults.standard.set(false, forKey: "viuBoasVindas")
        // As dicas que só aparecem uma vez voltam a aparecer.
        UserDefaults.standard.removeObject(forKey: "recebeuPagamentoApplePay")
        UserDefaults.standard.removeObject(forKey: "dispensouGuiaDoApplePay")
        UserDefaults.standard.removeObject(forKey: RegistarAlertaIntent.chaveDoPrimeiro)
        CategoriasIniciais.criarSeVazio(em: contexto)
        apagado = String(localized: "A app foi reposta.")
    }
}

// MARK: - Linhas e formulários partilhados

private struct LinhaDeRecorrenteEditavel: View {
    @Bindable var recorrente: Recorrente
    @State private var mostrarDetalhe = false

    var body: some View {
        HStack(spacing: 10) {
            Button { mostrarDetalhe = true } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(recorrente.nome)
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                    Text("dia \(recorrente.diaDoMes) · \(FormatadorDeMoeda.texto(recorrente.valor))")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(LinhaQueAfunda())
            Toggle("Ativa", isOn: $recorrente.ativa)
                .labelsHidden()
                .tint(Tema.dourado)
        }
        .padding(.vertical, 8)
        .sheet(isPresented: $mostrarDetalhe) {
            DetalheDaRecorrente(recorrente: recorrente)
        }
    }
}

private struct DetalheDaRecorrente: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var contexto
    @Bindable var recorrente: Recorrente

    @State private var temFidelizacao: Bool
    @State private var fidelizacao: Date

    init(recorrente: Recorrente) {
        self.recorrente = recorrente
        self.temFidelizacao = recorrente.fimDaFidelizacao != nil
        self.fidelizacao = recorrente.fimDaFidelizacao ?? Calendar.current.date(byAdding: .month, value: 12, to: .now) ?? .now
    }

    private var pagamentosOrdenados: [Transacao] {
        (recorrente.pagamentos ?? []).sorted { $0.data < $1.data }
    }

    private var subida: AnaliseDeRecorrentes.Subida? {
        AnaliseDeRecorrentes.detetarSubida(pagamentosOrdenados: pagamentosOrdenados.map(\.valor))
    }

    /// Há mais de 90 dias sem perguntar, e vale a pena perguntar.
    private var devePerguntarSeAindaUsa: Bool {
        AnaliseDeRecorrentes.usoPorConfirmar(
            eSubscricao: recorrente.eSubscricao,
            ativa: recorrente.ativa,
            ultimaPergunta: recorrente.ultimaPerguntaDeUso,
            hoje: .now
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CabecalhoDeEcra(legenda: "Contas fixas", titulo: recorrente.nome, aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Legenda("Por mês")
                            ValorEmEuros(valor: recorrente.valor, tamanho: 28)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Legenda("Por ano")
                            Text(FormatadorDeMoeda.texto(AnaliseDeRecorrentes.custoAnual(recorrente.valor)))
                                .font(Tema.fonte(17, .semibold))
                                .foregroundStyle(Tema.tinta)
                        }
                    }
                    if pagamentosOrdenados.count >= 2 {
                        Chart(pagamentosOrdenados) { pagamento in
                            LineMark(x: .value("Data", pagamento.data), y: .value("Valor", (pagamento.valor as NSDecimalNumber).doubleValue))
                                .foregroundStyle(Tema.douradoDaBarra)
                                .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                            PointMark(x: .value("Data", pagamento.data), y: .value("Valor", (pagamento.valor as NSDecimalNumber).doubleValue))
                                .foregroundStyle(Tema.douradoDaBarra)
                                .symbolSize(18)
                        }
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .frame(height: 50)
                        .padding(.top, 6)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cartao()

                if let subida {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Subiu \(FormatadorDeMoeda.texto(subida.diferenca)) (+\(Int((subida.fracao * 100).rounded()))%)")
                            .font(Tema.fonte(15, .semibold))
                            .foregroundStyle(Tema.tinta)
                        Text("De \(FormatadorDeMoeda.texto(subida.valorAntes)) para \(FormatadorDeMoeda.texto(subida.valorDepois)).")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .cartaoCafe()
                }

                if devePerguntarSeAindaUsa {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ainda usas \(recorrente.nome)?")
                            .font(Tema.fonte(15, .semibold))
                            .foregroundStyle(Tema.tinta)
                        HStack(spacing: 10) {
                            BotaoLume(titulo: "Sim", simbolo: "checkmark", estilo: .secundario) {
                                recorrente.ultimaPerguntaDeUso = .now
                                try? contexto.save()
                            }
                            BotaoLume(titulo: "Já não", simbolo: "xmark", estilo: .destrutivo) {
                                recorrente.ultimaPerguntaDeUso = .now
                                recorrente.ativa = false
                                try? contexto.save()
                            }
                        }
                    }
                    .padding(16)
                    .cartao(Tema.bege)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Toggle("É uma subscrição", isOn: $recorrente.eSubscricao)
                        .font(Tema.fonte(14))
                        .tint(Tema.dourado)
                    Divider().overlay(Tema.separador)
                    Toggle("Com fim de fidelização", isOn: $temFidelizacao)
                        .font(Tema.fonte(14))
                        .tint(Tema.dourado)
                    if temFidelizacao {
                        DatePicker("Acaba a", selection: $fidelizacao, displayedComponents: .date)
                            .font(Tema.fonte(14))
                            .environment(\.locale, FormatadorDeMoeda.localidade)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .cartao()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .animation(Tema.Movimento.mola, value: temFidelizacao)
        .onChange(of: temFidelizacao) { _, novo in
            recorrente.fimDaFidelizacao = novo ? fidelizacao : nil
            try? contexto.save()
        }
        .onChange(of: fidelizacao) { _, novo in
            guard temFidelizacao else { return }
            recorrente.fimDaFidelizacao = novo
            try? contexto.save()
        }
        .onChange(of: recorrente.eSubscricao) {
            try? contexto.save()
        }
    }
}

/// Um campo de texto com o marcador em cinzento legível (≥3,5:1).
func campoDeTexto(_ exemplo: String, texto: Binding<String>) -> some View {
    TextField(text: texto, prompt: Text(exemplo).foregroundStyle(Tema.placeholder)) {
        Text(exemplo)
    }
}

/// Um campo de euros vazio por omissão: "0,00 €" é o marcador, não um valor.
func campoDeEuros(_ valor: Binding<Decimal?>) -> some View {
    TextField(value: valor, format: .euros, prompt: Text(verbatim: FormatadorDeMoeda.texto(0)).foregroundStyle(Tema.placeholder)) {
        Text("Valor")
    }
    .keyboardType(.decimalPad)
    .monospacedDigit()
}

private struct FormularioDeConta: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    @Query private var contas: [Conta]
    @State private var nome = ""
    @State private var tipo = TipoConta.aOrdem
    @State private var saldoInicial: Decimal?
    @State private var desenho: DesenhoDoCartao?

    var body: some View {
        FolhaDeFormulario(
            legenda: "Contas e carteiras",
            titulo: "Nova conta",
            textoDoBotao: "Guardar conta",
            podeGuardar: !nome.trimmingCharacters(in: .whitespaces).isEmpty,
            aoGuardar: {
                let conta = Conta(nome: nome, tipo: tipo, saldoInicial: saldoInicial ?? .zero)
                conta.desenho = desenhoEscolhido.wrappedValue
                contexto.insert(conta)
                try? contexto.save()
                dismiss()
            },
            detentes: [.large]
        ) {
            CampoDeFormulario(legenda: "DESIGN DO CARTÃO") {
                EscolhaDeDesenho(desenho: desenhoEscolhido)
                    .padding(.vertical, 6)
            }
            CampoDeFormulario(legenda: "NOME") {
                campoDeTexto(String(localized: "Ex.: Revolut"), texto: $nome)
            }
            CampoDeFormulario(legenda: "TIPO") {
                SeletorDeFormulario(titulo: "Tipo", selecao: $tipo, texto: tipo.nome) {
                    ForEach(TipoConta.allCases, id: \.self) { Text($0.nome).tag($0) }
                }
            }
            CampoDeFormulario(legenda: "SALDO INICIAL") {
                campoDeEuros($saldoInicial)
            }
        }
    }

    /// Até se tocar num, sugere o primeiro desenho que nenhuma conta usa.
    private var desenhoEscolhido: Binding<DesenhoDoCartao> {
        Binding(
            get: { desenho ?? .sugestao(emUso: contas.map(\.desenho)) },
            set: { desenho = $0 }
        )
    }
}

/// Mudar o desenho de uma conta que já existe.
private struct MudarDesenhoView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    let conta: Conta
    @State private var desenho: DesenhoDoCartao

    init(conta: Conta) {
        self.conta = conta
        self._desenho = State(initialValue: conta.desenho)
    }

    var body: some View {
        FolhaDeFormulario(
            legenda: conta.nome,
            titulo: String(localized: "Design do cartão"),
            textoDoBotao: "Guardar design",
            podeGuardar: true,
            aoGuardar: {
                conta.desenho = desenho
                try? contexto.save()
                dismiss()
            },
            detentes: [.large]
        ) {
            EscolhaDeDesenho(desenho: $desenho)
        }
    }
}

private struct FormularioDeCategoria: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    let proximaOrdem: Int

    @State private var nome = ""
    @State private var simbolo = "tag"
    @State private var orcamento: Decimal?
    @State private var deducao: TipoDeDeducao?

    private static let simbolos = [
        "tag", "cart.fill", "fork.knife", "tram.fill", "house.fill",
        "play.rectangle.fill", "cross.case.fill", "ticket.fill",
        "gift.fill", "pawprint.fill", "book.fill", "tshirt.fill",
        "banknote.fill", "airplane", "briefcase.fill", "ellipsis",
    ]

    var body: some View {
        FolhaDeFormulario(
            legenda: "Categorias",
            titulo: "Nova categoria",
            textoDoBotao: "Guardar categoria",
            podeGuardar: !nome.trimmingCharacters(in: .whitespaces).isEmpty,
            aoGuardar: {
                let nova = Categoria(
                    nome: nome,
                    simbolo: simbolo,
                    corHex: "8E641F",
                    orcamentoMensal: (orcamento ?? .zero) > .zero ? orcamento : nil,
                    ordem: proximaOrdem
                )
                nova.deducao = deducao
                contexto.insert(nova)
                try? contexto.save()
                dismiss()
            }
        ) {
            CampoDeFormulario(legenda: "NOME") {
                campoDeTexto(String(localized: "Ex.: Animais"), texto: $nome)
            }
            CampoDeFormulario(legenda: "SÍMBOLO") {
                SeletorDeFormulario(titulo: "Símbolo", selecao: $simbolo, texto: "", simbolo: simbolo) {
                    ForEach(Self.simbolos, id: \.self) { nome in
                        Image(systemName: nome).tag(nome)
                    }
                }
            }
            CampoDeFormulario(legenda: "LIMITE MENSAL (OPCIONAL)") {
                campoDeEuros($orcamento)
            }
            CampoDeFormulario(legenda: "CONTA NO IRS COMO") {
                SeletorDeFormulario(titulo: "Conta no IRS como", selecao: $deducao, texto: deducao?.titulo ?? String(localized: "Não conta")) {
                    Text("Não conta").tag(TipoDeDeducao?.none)
                    ForEach(TipoDeDeducao.allCases) { tipo in
                        Text(tipo.titulo).tag(TipoDeDeducao?.some(tipo))
                    }
                }
            }
        }
        .onChange(of: nome) {
            // Uma sugestão pelo nome, enquanto não se escolheu outra coisa.
            if deducao == nil { deducao = DeducoesDoIRS.sugestao(paraCategoria: nome) }
        }
    }
}

private struct FormularioDeRecorrente: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    let categorias: [Categoria]

    @State private var nome = ""
    @State private var valor: Decimal?
    @State private var diaDoMes = 1
    @State private var categoria: Categoria?
    @State private var eSubscricao = false

    var body: some View {
        FolhaDeFormulario(
            legenda: "Contas fixas",
            titulo: "Nova conta fixa",
            textoDoBotao: "Guardar conta fixa",
            podeGuardar: !nome.trimmingCharacters(in: .whitespaces).isEmpty && (valor ?? .zero) > .zero,
            aoGuardar: {
                contexto.insert(Recorrente(
                    nome: nome,
                    valor: valor ?? .zero,
                    diaDoMes: diaDoMes,
                    categoria: categoria,
                    eSubscricao: eSubscricao
                ))
                try? contexto.save()
                dismiss()
            }
        ) {
            CampoDeFormulario(legenda: "NOME") {
                campoDeTexto(String(localized: "Ex.: Ginásio"), texto: $nome)
            }
            CampoDeFormulario(legenda: "VALOR") {
                campoDeEuros($valor)
            }
            CampoDeFormulario(legenda: "DIA DO MÊS") {
                Stepper("Dia \(diaDoMes)", value: $diaDoMes, in: 1...31)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
            }
            CampoDeFormulario(legenda: "CATEGORIA") {
                SeletorDeFormulario(titulo: "Categoria", selecao: $categoria, texto: categoria?.nome.traduzido ?? String(localized: "Sem categoria")) {
                    Text("Sem categoria").tag(Categoria?.none)
                    ForEach(categorias) { categoria in
                        Text(categoria.nome.traduzido).tag(Categoria?.some(categoria))
                    }
                }
            }
            CampoDeFormulario(legenda: "SUBSCRIÇÃO") {
                Toggle("É uma subscrição", isOn: $eSubscricao)
                    .labelsHidden()
                    .tint(Tema.dourado)
            }
        }
    }
}

/// Folha de formulário: cabeçalho padrão com fechar, campos com linha fina
/// e o botão principal (cinzento enquanto não se pode guardar).
struct FolhaDeFormulario<Conteudo: View>: View {
    @Environment(\.dismiss) private var dismiss

    let legenda: String
    let titulo: String
    let textoDoBotao: String
    let podeGuardar: Bool
    let aoGuardar: () -> Void
    var detentes: Set<PresentationDetent> = [.medium, .large]
    @ViewBuilder let conteudo: () -> Conteudo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: legenda, titulo: titulo, aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")
                conteudo()
                BotaoLume(titulo: textoDoBotao, acao: aoGuardar)
                    .disabled(!podeGuardar)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .scrollDismissesKeyboard(.interactively)
        .presentationDetents(detentes)
        .presentationDragIndicator(.visible)
    }
}

/// Campo com a legenda pequena em maiúsculas e uma hairline por baixo.
struct CampoDeFormulario<Conteudo: View>: View {
    let legenda: String
    @ViewBuilder let conteudo: () -> Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Legenda(legenda)
            conteudo()
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
            Divider().overlay(Tema.separador)
        }
    }
}

#Preview {
    DefinicoesView()
        .modelContainer(ContentorDeDados.emMemoria())
}

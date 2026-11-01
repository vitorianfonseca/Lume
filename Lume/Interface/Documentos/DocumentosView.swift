import PDFKit
import PhotosUI
import SwiftData
import SwiftUI
import VisionKit

/// O banco de documentos: faturas, contratos, apólices, extratos… tudo
/// digitalizado e lido, para se encontrar aqui ou pedindo à Lumi.
struct DocumentosView: View {
    /// Quando abre numa folha (a partir da Lumi), mostra o × para fechar.
    var aoFechar: (() -> Void)?
    /// Aberto dentro do Perfil: mostra a seta de voltar.
    var naPilha = false
    /// Abre a câmara assim que puder (o atalho "Digitalizar documento");
    /// volta a falso depois de usado, para não reabrir ao regressar.
    var digitalizarAgora: Binding<Bool> = .constant(false)
    /// Dentro de uma pasta: só os documentos dela, e o que se digitaliza
    /// aqui fica lá guardado.
    var pasta: PastaDeDocumentos?

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Documento.criadoEm, order: .reverse) private var todos: [Documento]
    @Query(sort: \PastaDeDocumentos.nome) private var pastas: [PastaDeDocumentos]
    @Namespace private var espacoDaGaleria
    @State private var novaPasta = false
    @State private var renomear = false
    @State private var nomeDaPasta = ""
    @State private var confirmarApagarPasta = false
    @State private var aSoltarEm: UUID?
    @State private var pesquisa = ""
    @State private var filtro: TipoDeDocumento?
    @State private var aDigitalizar = false
    @State private var aImportarFicheiro = false
    @State private var fotos: [PhotosPickerItem] = []
    @State private var aImportarFotos = false
    @State private var aLer = false
    @State private var paraRever: NovoDocumento?
    @State private var aberto: Documento?
    @State private var erro: String?

    private var termo: String { pesquisa.trimmingCharacters(in: .whitespaces) }

    /// Uma pasta apagada noutro aparelho não deixa documentos perdidos:
    /// os que apontam para ela contam como soltos.
    private func estaNaRaiz(_ documento: Documento) -> Bool {
        guard let id = documento.pastaID else { return true }
        return !pastas.contains { $0.id == id }
    }

    /// Os documentos deste ecrã: os da pasta, ou (na raiz) os soltos. A
    /// procurar ou a filtrar por tipo, a raiz procura em todas as pastas.
    private var documentos: [Documento] {
        if let pasta { return todos.filter { $0.pastaID == pasta.id } }
        if !termo.isEmpty || filtro != nil { return todos }
        return todos.filter(estaNaRaiz)
    }

    private func documentos(em pasta: PastaDeDocumentos) -> [Documento] {
        todos.filter { $0.pastaID == pasta.id }
    }

    private var visiveis: [Documento] {
        let porTipo = documentos.filter { filtro == nil || $0.tipo == filtro }
        guard !termo.isEmpty else {
            return porTipo.sorted { ($0.data ?? $0.criadoEm) > ($1.data ?? $1.criadoEm) }
        }
        let ids = PesquisaDeDocumentos.procurar(termo, em: porTipo.map(\.ficha)).map(\.id)
        // Uma palavra solta ("edp") também deve encontrar pelo título.
        let porTitulo = porTipo.filter {
            LeitorDeDocumentos.normalizar($0.titulo + " " + $0.entidade).contains(LeitorDeDocumentos.normalizar(termo))
        }
        let ordem = ids + porTitulo.map(\.id).filter { !ids.contains($0) }
        return ordem.compactMap { id in porTipo.first { $0.id == id } }
    }

    private var tiposPresentes: [TipoDeDocumento] {
        let base = pasta == nil ? todos : documentos
        return TipoDeDocumento.allCases.filter { tipo in base.contains { $0.tipo == tipo } }
    }

    /// Sem nada para mostrar: nem documentos, nem (na raiz) pastas.
    private var semNada: Bool {
        pasta == nil ? todos.isEmpty && pastas.isEmpty : documentos.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CabecalhoDeEcra(
                    legenda: legendaDoCabecalho, titulo: pasta?.nome ?? "Documentos",
                    aoVoltar: naPilha || pasta != nil ? { dismiss() } : aoFechar,
                    simboloDeVoltar: naPilha || pasta != nil ? "chevron.left" : "xmark"
                ) {
                    HStack(spacing: 8) {
                        BotaoDeExplicacao(titulo: "Banco de documentos", pontos: [
                            PontoDeExplicacao("text.viewfinder", "Leio cada documento", "E encontro-o quando me pedires: «encontra a fatura da luz de março»."),
                            PontoDeExplicacao("magnifyingglass", "Pesquisar", "Experimenta o nome de quem o emitiu, o tipo ou o mês."),
                            PontoDeExplicacao("folder", "Mover para uma pasta", "Mantém o dedo num documento e escolhe «Mover para»."),
                            PontoDeExplicacao("icloud", "Só para ti", "Guardo tudo só para ti, no teu iPhone e no teu iCloud."),
                        ])
                        menuDaPasta
                    }
                }

                if semNada {
                    vazio
                        .entrada(1)
                } else {
                    // Digitalizar é a razão de ser do ecrã: fica no topo,
                    // grande e dourado; importar é a alternativa ao lado.
                    acoes
                        .entrada(1)
                    VStack(alignment: .leading, spacing: 12) {
                        campoDePesquisa
                        filtros
                    }
                    .entrada(2)
                    if pasta == nil, termo.isEmpty, filtro == nil {
                        seccaoDasPastas
                            .entrada(3)
                    }
                    grelha
                        .entrada(4)
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, aoFechar == nil && !naPilha && pasta == nil ? 4 : Tema.topoDaFolha)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.fundo)
        .toolbar(.hidden, for: .navigationBar)
        .overlay { if aLer { aLerDocumento } }
        .animation(.snappy, value: filtro)
        .animation(.snappy, value: documentos.count)
        .fullScreenCover(isPresented: $aDigitalizar) {
            CameraDeDocumentos { paginas in
                aDigitalizar = false
                Task { await processar { await ProcessadorDeDocumentos.deImagens(paginas) } }
            } aoCancelar: {
                aDigitalizar = false
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $aImportarFicheiro, allowedContentTypes: [.pdf, .image]) { resultado in
            guard case .success(let url) = resultado else { return }
            Task { await importar(url) }
        }
        .photosPicker(isPresented: $aImportarFotos, selection: $fotos, maxSelectionCount: 10, matching: .images)
        .onChange(of: fotos) {
            guard !fotos.isEmpty else { return }
            let escolhidas = fotos
            fotos = []
            Task {
                await processar {
                    var imagens: [UIImage] = []
                    for item in escolhidas {
                        if let dados = try? await item.loadTransferable(type: Data.self), let imagem = UIImage(data: dados) {
                            imagens.append(imagem)
                        }
                    }
                    return await ProcessadorDeDocumentos.deImagens(imagens)
                }
            }
        }
        .sheet(item: $paraRever) { novo in
            RevisaoDeDocumentoView(novo: novo)
        }
        .fullScreenCover(item: $aberto) { documento in
            VisorDeDocumentos(documentos: visiveis, inicial: documento.id, pastas: pastas)
                .navigationTransition(.zoom(sourceID: documento.id, in: espacoDaGaleria))
        }
        .alert("Nova pasta", isPresented: $novaPasta) {
            TextField("Nome", text: $nomeDaPasta)
            Button("Cancelar", role: .cancel) {}
            Button("Criar") { criarPasta() }
        } message: {
            Text("Por exemplo: Casa, Carro, IRS 2026.")
        }
        .alert("Mudar o nome", isPresented: $renomear) {
            TextField("Nome", text: $nomeDaPasta)
            Button("Cancelar", role: .cancel) {}
            Button("Guardar") {
                let nome = nomeDaPasta.trimmingCharacters(in: .whitespaces)
                if let pasta, !nome.isEmpty { pasta.nome = nome; try? contexto.save() }
            }
        }
        .confirmationDialog("Apagar a pasta?", isPresented: $confirmarApagarPasta, titleVisibility: .visible) {
            Button("Apagar pasta", role: .destructive) { apagarPasta() }
        } message: {
            Text("Os documentos não se apagam: passam para fora da pasta.")
        }
        .alert("Não foi possível ler o documento", isPresented: Binding(get: { erro != nil }, set: { if !$0 { erro = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(erro ?? "")
        }
        #if DEBUG
        // Para as capturas: -visor abre o primeiro documento na galeria.
        .task {
            if CommandLine.arguments.contains("-visor"), pasta == nil {
                try? await Task.sleep(for: .seconds(1))
                aberto = visiveis.first
            }
        }
        #endif
        .task(id: digitalizarAgora.wrappedValue) {
            guard digitalizarAgora.wrappedValue else { return }
            digitalizarAgora.wrappedValue = false
            if VNDocumentCameraViewController.isSupported {
                aDigitalizar = true
            } else {
                aImportarFotos = true
            }
        }
    }

    // MARK: - Partes

    private var legendaDoCabecalho: String {
        let total = (pasta == nil ? todos : documentos).count
        switch total {
        case 0: return pasta == nil ? String(localized: "Os teus papéis") : String(localized: "Pasta vazia")
        case 1: return String(localized: "1 documento")
        default: return String(localized: "\(total) documentos")
        }
    }

    private var podeDigitalizar: Bool { VNDocumentCameraViewController.isSupported }

    /// "Digitalizar" (principal) e "Importar" (Fotos ou Ficheiros) lado a lado.
    private var acoes: some View {
        HStack(spacing: 10) {
            if podeDigitalizar {
                BotaoLume(titulo: String(localized: "Digitalizar"), simbolo: "doc.viewfinder") { aDigitalizar = true }
            }
            Menu {
                Button("Das Fotos", systemImage: "photo.on.rectangle") { aImportarFotos = true }
                Button("Dos Ficheiros", systemImage: "folder") { aImportarFicheiro = true }
            } label: {
                Label("Importar", systemImage: "square.and.arrow.down")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.castanho)
                    .frame(maxWidth: podeDigitalizar ? nil : .infinity, minHeight: 52)
                    .padding(.horizontal, podeDigitalizar ? 20 : 0)
                    // Ao lado do dourado, só o contorno: digitalizar manda.
                    .background(Tema.superficie, in: RoundedRectangle(cornerRadius: Tema.Raio.campo))
                    .overlay(RoundedRectangle(cornerRadius: Tema.Raio.campo).strokeBorder(Tema.separador))
                    .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.campo))
            }
            .buttonStyle(EscalaAoTocar())
            .accessibilityHint("Escolhe um documento das Fotos ou dos Ficheiros")
        }
    }

    private var vazio: some View {
        VStack(spacing: 16) {
            SeloInterativo(lado: 88, frases: [
                String(localized: "Digitaliza uma fatura e experimenta pedir-ma depois."),
                String(localized: "Guardo tudo só para ti, no teu iPhone e no teu iCloud."),
            ])
            Text(pasta == nil ? "Guarda aqui os teus papéis" : "Esta pasta está vazia")
                .font(Tema.fonte(20, .semibold))
                .foregroundStyle(Tema.tinta)
            Text(pasta == nil
                 ? "Faturas, contratos, apólices, extratos, IRS…"
                 : "Digitaliza aqui ou move documentos para cá.")
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tintaSuave)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 10) {
                if VNDocumentCameraViewController.isSupported {
                    BotaoLume(titulo: String(localized: "Digitalizar documento"), simbolo: "doc.viewfinder") { aDigitalizar = true }
                }
                BotaoLume(titulo: String(localized: "Importar das Fotos"), simbolo: "photo.on.rectangle", estilo: .secundario) { aImportarFotos = true }
                BotaoLume(titulo: String(localized: "Importar dos Ficheiros"), simbolo: "folder", estilo: .secundario) { aImportarFicheiro = true }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }

    private var campoDePesquisa: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Tema.tintaSuave)
            TextField("Procurar: «fatura EDP março»", text: $pesquisa)
                .font(Tema.fonte(15))
                .submitLabel(.search)
            if !pesquisa.isEmpty {
                Button { pesquisa = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Tema.placeholder)
                }
                .accessibilityLabel("Limpar")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(Tema.superficie, in: Capsule())
        .overlay(Capsule().strokeBorder(Tema.separador))
    }

    private var filtros: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(String(localized: "Todos"), ativo: filtro == nil) { filtro = nil }
                ForEach(tiposPresentes) { tipo in
                    chip(tipo.plural, ativo: filtro == tipo) { filtro = filtro == tipo ? nil : tipo }
                }
            }
        }
        .scrollClipDisabled()
    }

    private func chip(_ titulo: String, ativo: Bool, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            Text(titulo)
                .font(Tema.fonte(13, .medium))
                .foregroundStyle(ativo ? Tema.castanho : Tema.tintaSuave)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(ativo ? Tema.areia : Tema.superficie, in: Capsule())
                .overlay(Capsule().strokeBorder(ativo ? .clear : Tema.separador))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(ativo ? .isSelected : [])
    }

    private var grelha: some View {
        Group {
            if visiveis.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Tema.tintaSuave)
                    Text("Nada encontrado")
                        .font(Tema.fonte(16, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("Experimenta o nome de quem o emitiu, o tipo ou o mês.")
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tintaSuave)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 32)
                .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if pasta == nil, termo.isEmpty, filtro == nil, !pastas.isEmpty {
                        TituloDeSeccao(titulo: "Sem pasta")
                    }
                    // Uma galeria: três por linha, como nas Fotos.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 16) {
                        ForEach(visiveis) { documento in
                            Button { aberto = documento } label: {
                                MosaicoDeDocumento(documento: documento)
                            }
                            .buttonStyle(EscalaAoTocar())
                            .matchedTransitionSource(id: documento.id, in: espacoDaGaleria)
                            .transition(.cartao)
                            // Arrasta-se para cima de uma pasta para a meter lá.
                            .draggable(documento.id.uuidString) {
                                Miniatura(dados: documento.miniatura, tipo: documento.tipo)
                                    .frame(width: 72, height: 96)
                            }
                            .contextMenu { menuDoDocumento(documento) }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pastas

    private var seccaoDasPastas: some View {
        VStack(alignment: .leading, spacing: 12) {
            // "Nova pasta" fica só no cartão tracejado, no fim da fila.
            TituloDeSeccao(titulo: "Pastas")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(pastas) { pasta in
                        NavigationLink {
                            DocumentosView(pasta: pasta)
                        } label: {
                            CartaoDePasta(nome: pasta.nome, documentos: documentos(em: pasta), destacada: aSoltarEm == pasta.id)
                        }
                        .buttonStyle(EscalaAoTocar())
                        .dropDestination(for: String.self) { ids, _ in
                            mover(ids.compactMap(UUID.init(uuidString:)), para: pasta)
                            return true
                        } isTargeted: { aSoltarEm = $0 ? pasta.id : (aSoltarEm == pasta.id ? nil : aSoltarEm) }
                    }
                    Button { pedirNovaPasta() } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "folder.badge.plus")
                                .font(.system(size: 24, weight: .regular))
                                .foregroundStyle(Tema.castanho)
                            Text("Nova pasta")
                                .font(Tema.fonte(13, .medium))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        .frame(width: CartaoDePasta.largura, height: CartaoDePasta.altura)
                        .background {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Tema.separador, style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        }
                    }
                    .buttonStyle(EscalaAoTocar())
                }
                .animation(Tema.Movimento.mola, value: aSoltarEm)
            }
            .scrollClipDisabled()
        }
    }

    @ViewBuilder
    private var menuDaPasta: some View {
        if pasta != nil {
            Menu {
                Button("Mudar o nome", systemImage: "pencil") {
                    nomeDaPasta = pasta?.nome ?? ""
                    renomear = true
                }
                Button("Apagar pasta", systemImage: "trash", role: .destructive) { confirmarApagarPasta = true }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.tinta)
                    .frame(width: BotaoRedondo.tamanho, height: BotaoRedondo.tamanho)
                    .background(Tema.bege, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Opções da pasta")
        }
    }

    @ViewBuilder
    private func menuDoDocumento(_ documento: Documento) -> some View {
        Menu("Mover para", systemImage: "folder") {
            ForEach(pastas.filter { $0.id != documento.pastaID }) { destino in
                Button(destino.nome, systemImage: "folder") { mover([documento.id], para: destino) }
            }
            if documento.pastaID != nil {
                Button("Tirar da pasta", systemImage: "tray.and.arrow.up") { mover([documento.id], para: nil) }
            }
            Divider()
            Button("Nova pasta…", systemImage: "folder.badge.plus") { pedirNovaPasta(levando: documento) }
        }
        Button("Apagar", systemImage: "trash", role: .destructive) {
            withAnimation(Tema.Movimento.mola) {
                contexto.delete(documento)
                try? contexto.save()
            }
        }
    }

    /// O documento que vai para a pasta a criar ("Nova pasta…" no menu).
    @State private var levarParaANova: UUID?

    private func pedirNovaPasta(levando documento: Documento? = nil) {
        levarParaANova = documento?.id
        nomeDaPasta = ""
        novaPasta = true
    }

    private func criarPasta() {
        let nome = nomeDaPasta.trimmingCharacters(in: .whitespaces)
        guard !nome.isEmpty else { return }
        let nova = PastaDeDocumentos(nome: nome)
        withAnimation(Tema.Movimento.mola) {
            contexto.insert(nova)
            if let levarParaANova { mover([levarParaANova], para: nova) }
            try? contexto.save()
        }
        levarParaANova = nil
    }

    private func mover(_ ids: [UUID], para destino: PastaDeDocumentos?) {
        withAnimation(Tema.Movimento.mola) {
            for documento in todos where ids.contains(documento.id) {
                documento.pastaID = destino?.id
            }
            try? contexto.save()
        }
    }

    private func apagarPasta() {
        guard let pasta else { return }
        for documento in documentos { documento.pastaID = nil }
        contexto.delete(pasta)
        try? contexto.save()
        dismiss()
    }

    private var aLerDocumento: some View {
        ZStack {
            Tema.fundo.opacity(0.92).ignoresSafeArea()
            VStack(spacing: 12) {
                SeloDaLumi(lado: 88, estado: .aPensar)
                Text("A ler o documento…")
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .transition(.opacity)
    }

    // MARK: - Ler e guardar

    private func importar(_ url: URL) async {
        let acesso = url.startAccessingSecurityScopedResource()
        defer { if acesso { url.stopAccessingSecurityScopedResource() } }
        guard let dados = try? Data(contentsOf: url) else {
            erro = String(localized: "Não consegui abrir esse ficheiro.")
            return
        }
        await processar {
            if url.pathExtension.lowercased() == "pdf" {
                return await ProcessadorDeDocumentos.dePDF(dados)
            }
            guard let imagem = UIImage(data: dados) else { return nil }
            return await ProcessadorDeDocumentos.deImagens([imagem])
        }
    }

    private func processar(_ ler: () async -> ProcessadorDeDocumentos.Resultado?) async {
        withAnimation { aLer = true }
        let resultado = await ler()
        withAnimation { aLer = false }
        guard let resultado else {
            erro = String(localized: "Experimenta outra vez, com o documento bem iluminado e direito.")
            return
        }
        let leitura = LeitorDeDocumentos.ler(resultado.texto)
        paraRever = NovoDocumento(resultado: resultado, leitura: leitura, pastaID: pasta?.id)
    }
}

/// Um documento lido, à espera de ser revisto e guardado.
struct NovoDocumento: Identifiable {
    let id = UUID()
    let resultado: ProcessadorDeDocumentos.Resultado
    let leitura: LeitorDeDocumentos.Leitura
    var pastaID: UUID?
}

// MARK: - Mosaico

private struct MosaicoDeDocumento: View {
    let documento: Documento

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Miniatura(dados: documento.miniatura, tipo: documento.tipo)
                .aspectRatio(0.75, contentMode: .fit)
            VStack(alignment: .leading, spacing: 1) {
                Text(documento.titulo)
                    .font(Tema.fonte(13, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(1)
                    .multilineTextAlignment(.leading)
                Text(legenda)
                    .font(Tema.fonte(11))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Data e valor — o tipo já se vê no selo da miniatura.
    private var legenda: String {
        var partes: [String] = []
        if let data = documento.data { partes.append(data.formatted(.dateTime.day().month(.abbreviated).year())) }
        if let valor = documento.valor { partes.append(FormatadorDeMoeda.texto(valor)) }
        return partes.isEmpty ? documento.tipo.nome : partes.joined(separator: " · ")
    }
}

/// A miniatura da primeira página, ou o símbolo do tipo.
struct Miniatura: View {
    let dados: Data?
    let tipo: TipoDeDocumento
    /// Em miniaturas muito pequenas (fita do visor, leque da pasta) o selo
    /// do tipo tapava a folha toda.
    var selo = true
    var raio: CGFloat = 14

    var body: some View {
        RoundedRectangle(cornerRadius: raio, style: .continuous)
            .fill(Tema.superficie)
            .overlay {
                if let dados, let imagem = UIImage(data: dados) {
                    Image(uiImage: imagem)
                        .resizable()
                        .scaledToFill()
                } else {
                    FolhaSemImagem(tipo: tipo)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: raio, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: raio, style: .continuous).strokeBorder(Tema.separador))
            .overlay(alignment: .bottomLeading) {
                if selo {
                Image(systemName: tipo.simbolo)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Tema.castanho)
                    .frame(width: 26, height: 26)
                    .background(Tema.areia, in: Circle())
                    .padding(8)
                }
            }
            .sombraDeCartao()
    }
}

/// Sem fotografia (um PDF importado sem miniatura): uma folha de papel
/// desenhada, com o símbolo do tipo e linhas de texto, em vez de um
/// quadrado vazio.
struct FolhaSemImagem: View {
    let tipo: TipoDeDocumento

    var body: some View {
        GeometryReader { g in
            let margem = g.size.width * 0.14
            VStack(alignment: .leading, spacing: g.size.height * 0.045) {
                Image(systemName: tipo.simbolo)
                    .font(.system(size: g.size.width * 0.16, weight: .light))
                    .foregroundStyle(Tema.castanho)
                    .padding(.bottom, g.size.height * 0.03)
                ForEach(0..<6, id: \.self) { i in
                    Capsule()
                        .fill(Tema.separador)
                        .frame(width: (g.size.width - margem * 2) * [1, 0.86, 0.94, 0.7, 0.9, 0.5][i], height: 3)
                }
            }
            .padding(margem)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(Tema.fundo)
    }
}

// MARK: - Rever antes de guardar

struct RevisaoDeDocumentoView: View {
    let novo: NovoDocumento

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @State private var titulo: String
    @State private var tipo: TipoDeDocumento
    @State private var entidade: String
    @State private var temData: Bool
    @State private var data: Date
    @State private var valor: Decimal?

    init(novo: NovoDocumento) {
        self.novo = novo
        let l = novo.leitura
        _titulo = State(initialValue: l.titulo())
        _tipo = State(initialValue: l.tipo)
        _entidade = State(initialValue: l.entidade ?? "")
        _temData = State(initialValue: l.data != nil)
        _data = State(initialValue: l.data ?? .now)
        _valor = State(initialValue: l.valor)
    }

    var body: some View {
        FolhaDeFormulario(
            legenda: "Banco de documentos",
            titulo: String(localized: "Confirma o documento"),
            textoDoBotao: "Guardar documento",
            podeGuardar: !titulo.trimmingCharacters(in: .whitespaces).isEmpty,
            aoGuardar: guardar,
            detentes: [.large]
        ) {
            HStack(alignment: .top, spacing: 14) {
                Miniatura(dados: novo.resultado.miniatura, tipo: tipo)
                    .frame(width: 96, height: 128)
                VStack(alignment: .leading, spacing: 6) {
                    Text(novo.resultado.paginas == 1 ? String(localized: "1 página") : String(localized: "\(novo.resultado.paginas) páginas"))
                        .font(Tema.fonte(13, .medium))
                        .foregroundStyle(Tema.tintaSuave)
                    Text("Preenchi o que li. Corrige o que estiver mal.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            CampoDeFormulario(legenda: "TÍTULO") {
                campoDeTexto(String(localized: "Ex.: Fatura EDP · março 2025"), texto: $titulo)
            }
            CampoDeFormulario(legenda: "TIPO") {
                SeletorDeFormulario(titulo: "Tipo", selecao: $tipo, texto: tipo.nome, simbolo: tipo.simbolo) {
                    ForEach(TipoDeDocumento.allCases) { Label($0.nome, systemImage: $0.simbolo).tag($0) }
                }
            }
            CampoDeFormulario(legenda: "EMITIDO POR") {
                campoDeTexto(String(localized: "Ex.: EDP"), texto: $entidade)
            }
            CampoDeFormulario(legenda: "DATA DO DOCUMENTO") {
                Toggle("Tem data", isOn: $temData.animation())
                    .tint(Tema.dourado)
                if temData {
                    DatePicker("Data", selection: $data, displayedComponents: .date)
                        .labelsHidden()
                }
            }
            CampoDeFormulario(legenda: "VALOR (OPCIONAL)") {
                campoDeEuros($valor)
            }
        }
        .onChange(of: tipo) { _, novoTipo in
            // O título sugerido acompanha o tipo, até ser mudado à mão.
            let antes = LeitorDeDocumentos.Leitura(tipo: novo.leitura.tipo, entidade: novo.leitura.entidade, data: novo.leitura.data).titulo()
            if titulo == antes {
                titulo = LeitorDeDocumentos.Leitura(tipo: novoTipo, entidade: novo.leitura.entidade, data: novo.leitura.data).titulo()
            }
        }
    }

    private func guardar() {
        let documento = Documento(
            titulo: titulo.trimmingCharacters(in: .whitespaces),
            tipo: tipo,
            entidade: entidade.trimmingCharacters(in: .whitespaces),
            data: temData ? data : nil,
            valor: (valor ?? .zero) > .zero ? valor : nil,
            texto: novo.resultado.texto,
            paginas: novo.resultado.paginas,
            pdf: novo.resultado.pdf,
            miniatura: novo.resultado.miniatura
        )
        documento.pastaID = novo.pastaID
        contexto.insert(documento)
        try? contexto.save()
        dismiss()
    }
}

// MARK: - Ver um documento

struct DocumentoView: View {
    let documento: Documento

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @State private var confirmarApagar = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
                VStack(alignment: .leading, spacing: 2) {
                    Text(documento.titulo)
                        .font(Tema.fonte(16, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .lineLimit(1)
                    Text(detalhe)
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .lineLimit(1)
                }
                Spacer()
                if let pdf = documento.pdf, let url = ProcessadorDeDocumentos.ficheiroTemporario(pdf, titulo: documento.titulo) {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tema.tinta)
                            .frame(width: 42, height: 42)
                            .background(Tema.bege, in: Circle())
                    }
                    .accessibilityLabel("Partilhar")
                }
                Menu {
                    Button("Apagar documento", systemImage: "trash", role: .destructive) { confirmarApagar = true }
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
            .padding(.vertical, 12)

            if let pdf = documento.pdf {
                VistaDePDF(dados: pdf)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 12)
            } else {
                Spacer()
                Text("Este documento ainda não chegou do iCloud.")
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
                Spacer()
            }
        }
        .background(Tema.fundo)
        .confirmationDialog("Apagar este documento?", isPresented: $confirmarApagar, titleVisibility: .visible) {
            Button("Apagar", role: .destructive) {
                contexto.delete(documento)
                try? contexto.save()
                dismiss()
            }
        }
    }

    private var detalhe: String {
        var partes: [String] = []
        if !documento.entidade.isEmpty { partes.append(documento.entidade) }
        if let data = documento.data { partes.append(data.formatted(date: .abbreviated, time: .omitted)) }
        if let valor = documento.valor { partes.append(FormatadorDeMoeda.texto(valor)) }
        return partes.isEmpty ? documento.tipo.nome : partes.joined(separator: " · ")
    }
}

/// O PDF, com zoom e páginas seguidas.
struct VistaDePDF: UIViewRepresentable {
    let dados: Data

    func makeUIView(context: Context) -> PDFView {
        let vista = PDFView()
        vista.autoScales = true
        vista.displayMode = .singlePageContinuous
        vista.backgroundColor = .clear
        vista.document = PDFDocument(data: dados)
        return vista
    }

    func updateUIView(_ vista: PDFView, context: Context) {}
}

/// Abre um documento pelo id (os cartões da Lumi guardam só o id).
struct DocumentoPorID: View {
    let id: UUID
    @Query private var documentos: [Documento]

    init(id: UUID) {
        self.id = id
        _documentos = Query(filter: #Predicate<Documento> { $0.id == id })
    }

    var body: some View {
        if let documento = documentos.first {
            DocumentoView(documento: documento)
        } else {
            VStack(spacing: 12) {
                SeloDaLumi(lado: 72, animado: false)
                Text("Este documento já não existe.")
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tintaSuave)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Tema.fundo)
        }
    }
}

// MARK: - Câmara de documentos

/// A câmara de documentos do sistema: deteta as margens, endireita e tira
/// várias páginas seguidas.
struct CameraDeDocumentos: UIViewControllerRepresentable {
    let aoTerminar: ([UIImage]) -> Void
    let aoCancelar: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let camara = VNDocumentCameraViewController()
        camara.delegate = context.coordinator
        return camara
    }

    func updateUIViewController(_ camara: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordenador { Coordenador(self) }

    final class Coordenador: NSObject, VNDocumentCameraViewControllerDelegate {
        let pai: CameraDeDocumentos
        init(_ pai: CameraDeDocumentos) { self.pai = pai }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            pai.aoTerminar((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            pai.aoCancelar()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            pai.aoCancelar()
        }
    }
}

// MARK: - Cartão da Lumi

/// Os documentos que a Lumi encontrou: tocar abre.
struct CartaoDeDocumentosDaLumi: View {
    let fichas: [FichaDeDocumento]
    let aoAbrir: (UUID) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(fichas.enumerated()), id: \.element.id) { i, ficha in
                Button { aoAbrir(ficha.id) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: ficha.tipo.simbolo)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Tema.castanho)
                            .frame(width: 38, height: 38)
                            .background(Tema.cafe, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ficha.titulo)
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                                .lineLimit(1)
                            Text(legenda(ficha))
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Tema.placeholder)
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if i < fichas.count - 1 { Divider().overlay(Tema.separador) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .cartao()
    }

    private func legenda(_ ficha: FichaDeDocumento) -> String {
        var partes: [String] = []
        if !ficha.entidade.isEmpty { partes.append(ficha.entidade) }
        if let data = ficha.data { partes.append(data.formatted(.dateTime.day().month(.abbreviated).year())) }
        if let valor = ficha.valor { partes.append(FormatadorDeMoeda.texto(valor)) }
        return partes.isEmpty ? ficha.tipo.nome : partes.joined(separator: " · ")
    }
}

#if DEBUG
/// Três documentos de exemplo (sem PDF) para capturas e testes à mão.
enum DocumentosDeExemplo {
    @MainActor
    static func inserir(em contexto: ModelContext) {
        let calendario = Calendar.current
        func dia(_ a: Int, _ m: Int, _ d: Int) -> Date { calendario.date(from: DateComponents(year: a, month: m, day: d))! }
        let exemplos: [Documento] = [
            Documento(titulo: "Fatura EDP · setembro 2026", tipo: .fatura, entidade: "EDP", data: dia(2026, 9, 14), valor: 43.87, texto: "edp fatura eletricidade"),
            Documento(titulo: "Contrato de arrendamento", tipo: .contrato, entidade: "Senhorio", data: dia(2024, 9, 1), texto: "contrato arrendamento casa renda"),
            Documento(titulo: "Apólice auto Fidelidade", tipo: .seguro, entidade: "Fidelidade", data: dia(2026, 1, 10), valor: 310, texto: "seguro automovel"),
            Documento(titulo: "Recibo de vencimento · setembro 2026", tipo: .salario, entidade: "Empresa", data: dia(2026, 9, 30), valor: 1450),
        ]
        exemplos.forEach(contexto.insert)
        // Uma pasta com o contrato e o seguro, para se ver a fila de pastas.
        let casa = PastaDeDocumentos(nome: "Casa e carro")
        contexto.insert(casa)
        exemplos[1].pastaID = casa.id
        exemplos[2].pastaID = casa.id
        contexto.insert(PastaDeDocumentos(nome: "IRS 2026"))
        try? contexto.save()
    }
}
#endif

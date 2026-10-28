import SwiftData
import SwiftUI

// MARK: - Cartão de pasta

/// Uma pasta na fila de pastas: até três miniaturas em leque por cima,
/// o nome e quantos documentos tem. Acende quando se arrasta um documento
/// para cima dela.
struct CartaoDePasta: View {
    static let largura: CGFloat = 132
    static let altura: CGFloat = 150

    let nome: String
    let documentos: [Documento]
    var destacada = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            leque
                .frame(maxWidth: .infinity)
                .frame(height: 80)
            VStack(alignment: .leading, spacing: 1) {
                Text(nome)
                    .font(Tema.fonte(14, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(1)
                Text(documentos.count == 1 ? String(localized: "1 documento") : String(localized: "\(documentos.count) documentos"))
                    .font(Tema.fonte(11))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .padding(12)
        .frame(width: Self.largura, height: Self.altura)
        .cartao(raio: 18)
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Tema.dourado, lineWidth: destacada ? 2 : 0)
        }
        .scaleEffect(destacada ? 1.05 : 1)
        .accessibilityElement(children: .combine)
    }

    /// As três mais recentes, abertas em leque; sem nenhuma, uma pasta.
    @ViewBuilder
    private var leque: some View {
        let primeiras = Array(documentos.prefix(3))
        if primeiras.isEmpty {
            Image(systemName: "folder.fill")
                .font(.system(size: 40))
                .foregroundStyle(Tema.areia)
        } else {
            ZStack {
                ForEach(Array(primeiras.enumerated().reversed()), id: \.element.id) { i, documento in
                    let angulo = primeiras.count == 1 ? 0 : (Double(i) - Double(primeiras.count - 1) / 2) * -9
                    Miniatura(dados: documento.miniatura, tipo: documento.tipo, selo: false, raio: 8)
                        .frame(width: 52, height: 70)
                        .rotationEffect(.degrees(angulo), anchor: .bottom)
                        .offset(x: CGFloat(angulo) * -1.4)
                }
            }
        }
    }
}

// MARK: - Visor

/// Os documentos em ecrã inteiro, como uma galeria: desliza-se para o
/// lado para passar ao seguinte, toca-se para esconder os botões, e a fita
/// de miniaturas em baixo salta para qualquer um. Os PDFs têm zoom.
struct VisorDeDocumentos: View {
    let documentos: [Documento]
    let pastas: [PastaDeDocumentos]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var contexto
    @State private var atual: UUID
    @State private var controlos = true
    @State private var confirmarApagar = false
    @State private var detalhes: Documento?
    @State private var larguraDaFita: CGFloat = 0

    init(documentos: [Documento], inicial: UUID, pastas: [PastaDeDocumentos]) {
        self.documentos = documentos
        self.pastas = pastas
        _atual = State(initialValue: inicial)
    }

    private var documento: Documento? { documentos.first { $0.id == atual } }
    private var posicao: Int { (documentos.firstIndex { $0.id == atual } ?? 0) + 1 }

    var body: some View {
        TabView(selection: $atual) {
            ForEach(documentos) { documento in
                PaginaDoVisor(documento: documento)
                    .tag(documento.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Tema.fundo.ignoresSafeArea())
        .onTapGesture { withAnimation(Tema.Movimento.rapido) { controlos.toggle() } }
        .overlay(alignment: .top) { if controlos { topo.transition(.move(edge: .top).combined(with: .opacity)) } }
        .overlay(alignment: .bottom) { if controlos && documentos.count > 1 { fita.transition(.move(edge: .bottom).combined(with: .opacity)) } }
        .statusBarHidden(!controlos)
        .sensoryFeedback(.selection, trigger: atual)
        .sheet(item: $detalhes) { DocumentoView(documento: $0) }
        .confirmationDialog("Apagar este documento?", isPresented: $confirmarApagar, titleVisibility: .visible) {
            Button("Apagar", role: .destructive, action: apagar)
        }
    }

    private var topo: some View {
        HStack(spacing: 10) {
            BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
            VStack(spacing: 1) {
                Text(documento?.titulo ?? "")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(1)
                if documentos.count > 1 {
                    Text("\(posicao) de \(documentos.count)")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .contentTransition(.numericText())
                }
            }
            .frame(maxWidth: .infinity)
            if let documento, let pdf = documento.pdf,
               let url = ProcessadorDeDocumentos.ficheiroTemporario(pdf, titulo: documento.titulo) {
                ShareLink(item: url) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tema.tinta)
                        .frame(width: BotaoRedondo.tamanho, height: BotaoRedondo.tamanho)
                        .background(Tema.bege, in: Circle())
                }
                .accessibilityLabel("Partilhar")
            }
            Menu {
                if let documento {
                    Button("Detalhes", systemImage: "info.circle") { detalhes = documento }
                    if !pastas.isEmpty {
                        Menu("Mover para", systemImage: "folder") {
                            ForEach(pastas.filter { $0.id != documento.pastaID }) { pasta in
                                Button(pasta.nome, systemImage: "folder") { documento.pastaID = pasta.id; try? contexto.save() }
                            }
                            if documento.pastaID != nil {
                                Button("Tirar da pasta", systemImage: "tray.and.arrow.up") { documento.pastaID = nil; try? contexto.save() }
                            }
                        }
                    }
                    Button("Apagar documento", systemImage: "trash", role: .destructive) { confirmarApagar = true }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Tema.tinta)
                    .frame(width: BotaoRedondo.tamanho, height: BotaoRedondo.tamanho)
                    .background(Tema.bege, in: Circle())
            }
            .accessibilityLabel("Mais opções")
        }
        .padding(.horizontal, Tema.topoDaFolha)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(Tema.fundo.opacity(0.94))
    }

    /// Miniaturas pequenas; a atual maior e com contorno dourado.
    private var fita: some View {
        ScrollViewReader { leitor in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(documentos) { documento in
                        let escolhido = documento.id == atual
                        Button {
                            withAnimation(Tema.Movimento.mola) { atual = documento.id }
                        } label: {
                            Miniatura(dados: documento.miniatura, tipo: documento.tipo, selo: false, raio: 6)
                                .frame(width: escolhido ? 42 : 32, height: escolhido ? 56 : 44)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(Tema.dourado, lineWidth: escolhido ? 2 : 0)
                                }
                        }
                        .buttonStyle(.plain)
                        .id(documento.id)
                        .accessibilityLabel(documento.titulo)
                    }
                }
                .padding(.horizontal, Tema.margemDoEcra)
                // Poucas, ficam ao centro; muitas, deslizam.
                .frame(minWidth: larguraDaFita)
                .frame(height: 64)
                .animation(Tema.Movimento.mola, value: atual)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { larguraDaFita = $0 }
            .onAppear { leitor.scrollTo(atual, anchor: .center) }
            .onChange(of: atual) { withAnimation(Tema.Movimento.mola) { leitor.scrollTo(atual, anchor: .center) } }
        }
        .padding(.vertical, 8)
        .background(Tema.fundo.opacity(0.94))
    }

    private func apagar() {
        guard let documento else { return }
        let restantes = documentos.filter { $0.id != documento.id }
        contexto.delete(documento)
        try? contexto.save()
        if let seguinte = restantes.first { atual = seguinte.id } else { dismiss() }
    }
}

/// Uma página do visor: o PDF (com zoom e as páginas todas), a
/// fotografia, ou a folha desenhada quando ainda não há nenhum dos dois.
private struct PaginaDoVisor: View {
    let documento: Documento

    var body: some View {
        Group {
            if let pdf = documento.pdf {
                VistaDePDF(dados: pdf)
            } else if let dados = documento.miniatura, let imagem = UIImage(data: dados) {
                Image(uiImage: imagem)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                FolhaSemImagem(tipo: documento.tipo)
                    .aspectRatio(0.72, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .sombraDeCartao()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 72)
        .padding(.bottom, 84)
    }
}

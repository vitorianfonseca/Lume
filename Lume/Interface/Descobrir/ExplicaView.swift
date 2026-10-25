import PhotosUI
import SwiftUI

/// "Explica-me isto": fotografa uma carta, fatura ou contrato e lê-a em
/// português simples. O texto é lido no iPhone; só sai dele se a pessoa
/// tocar em "Usar o Claude".
struct ExplicaView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var fotoEscolhida: PhotosPickerItem?
    @State private var aFotografar = false
    @State private var linhas: [String] = []
    @State private var explicacao: Explicacao?
    @State private var aTrabalhar = false
    @State private var erro: String?
    @State private var textoAberto = false

    private var texto: String { linhas.joined(separator: "\n") }
    private var chaveClaude: String? {
        guard let chave = CofreDeChaves.ler(CofreDeChaves.contaClaude), !chave.isEmpty else { return nil }
        return chave
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: "Explica-me isto", aoVoltar: { dismiss() })

                Text("Uma carta das Finanças, uma fatura, um contrato: fotografa e a Lume explica o que diz e o que tens de fazer.")
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    if CamaraDoTalao.disponivel {
                        BotaoLume(titulo: "Fotografar", simbolo: "camera", estilo: .secundario) { aFotografar = true }
                    }
                    PhotosPicker(selection: $fotoEscolhida, matching: .images) {
                        Label("Escolher da galeria", systemImage: "photo")
                            .font(Tema.fonte(15, .semibold))
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(EstiloDeBotaoLume(estilo: .secundario, fundoPersonalizado: nil))
                }

                if aTrabalhar {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(linhas.isEmpty ? "A ler o documento…" : "A explicar…")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }

                if let erro {
                    Text(erro)
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.aviso)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let explicacao { cartao(explicacao) }

                if !linhas.isEmpty {
                    if explicacao == nil && !aTrabalhar && !ExplicadorDeDocumentos.noDispositivoDisponivel {
                        Label("A explicação precisa do Apple Intelligence ativo. Aqui está o texto que a Lume leu.",
                              systemImage: "sparkles")
                            .font(Tema.fonte(13, .medium))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    textoReconhecido
                    if let chaveClaude, !aTrabalhar {
                        BotaoLume(titulo: "Usar o Claude para uma explicação melhor", simbolo: "sparkles", estilo: .secundario) {
                            Task { await explicarComClaude(chave: chaveClaude) }
                        }
                    }
                }

                Label("Nada sai do iPhone sem tu tocares em Usar o Claude.", systemImage: "lock")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .navigationTitle("Explica-me isto")
        .toolbar(.hidden, for: .navigationBar)
        .animation(.snappy, value: explicacao)
        .onChange(of: fotoEscolhida) {
            guard let fotoEscolhida else { return }
            Task {
                if let dados = try? await fotoEscolhida.loadTransferable(type: Data.self) { await processar(dados) }
            }
        }
        .fullScreenCover(isPresented: $aFotografar) {
            CamaraDoTalao { dados in Task { await processar(dados) } }
                .ignoresSafeArea()
        }
        .task { await prepararParaCapturas() }
    }

    // MARK: - Trabalho

    private func processar(_ dados: Data) async {
        aTrabalhar = true
        erro = nil
        explicacao = nil
        linhas = []
        defer { aTrabalhar = false }
        do {
            linhas = try await LeitorDeTalao.reconhecerTexto(em: dados)
        } catch {
            erro = "Não consegui ler texto nesta imagem. Tenta com mais luz e o documento direito."
            return
        }
        guard ExplicadorDeDocumentos.noDispositivoDisponivel else { return }
        do {
            explicacao = try await ExplicadorDeDocumentos.explicarNoDispositivo(texto: texto)
        } catch {
            erro = "Não consegui explicar este documento. O texto lido está abaixo."
        }
    }

    private func explicarComClaude(chave: String) async {
        aTrabalhar = true
        erro = nil
        defer { aTrabalhar = false }
        do {
            explicacao = try await ExplicadorDeDocumentos.explicarComClaude(texto: texto, chave: chave)
        } catch {
            erro = "O Claude não respondeu. Verifica a ligação e a chave em Perfil → Inteligência."
        }
    }

    /// "-imagemDeTeste <caminho>" lê uma imagem do disco — só para capturas.
    private func prepararParaCapturas() async {
        #if DEBUG
        guard let caminho = UserDefaults.standard.string(forKey: "imagemDeTeste"),
              let dados = FileManager.default.contents(atPath: caminho) else { return }
        await processar(dados)
        #endif
    }

    // MARK: - Partes

    private func cartao(_ explicacao: Explicacao) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Legenda(explicacao.tipo.isEmpty ? "Documento" : explicacao.tipo)
            Text(explicacao.resumo)
                .font(Tema.fonte(16, .medium))
                .foregroundStyle(Tema.tinta)
                .fixedSize(horizontal: false, vertical: true)
            if explicacao.valor != nil || explicacao.prazo != nil {
                HStack(spacing: 8) {
                    if let valor = explicacao.valor {
                        etiqueta(FormatadorDeMoeda.texto(valor), simbolo: "eurosign")
                    }
                    if let prazo = explicacao.prazo {
                        etiqueta(prazo, simbolo: "calendar")
                    }
                }
            }
            if !explicacao.oQueFazer.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Legenda("O que fazer")
                    ForEach(Array(explicacao.oQueFazer.enumerated()), id: \.offset) { indice, passo in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("\(indice + 1).")
                                .font(Tema.fonte(14, .semibold))
                                .foregroundStyle(Tema.castanho)
                            Text(passo)
                                .font(Tema.fonte(14))
                                .foregroundStyle(Tema.tinta)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            Text("Explicação automática — confirma sempre no documento original.")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    private func etiqueta(_ texto: String, simbolo: String) -> some View {
        Label(texto, systemImage: simbolo)
            .font(Tema.fonte(12, .semibold))
            .foregroundStyle(Tema.castanho)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Tema.bege, in: Capsule())
    }

    private var textoReconhecido: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.snappy) { textoAberto.toggle() }
            } label: {
                HStack {
                    Legenda("Texto lido (\(linhas.count) linhas)")
                    Spacer()
                    Image(systemName: textoAberto ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tema.tintaFosca)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text(texto)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tinta)
                .lineLimit(textoAberto ? nil : 4)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .cartao()
    }
}

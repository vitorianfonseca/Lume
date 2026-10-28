import PhotosUI
import SwiftUI

/// "Explica-me isto": fotografa uma carta, fatura ou contrato e lê-a em
/// português simples. O texto é lido no iPhone; só sai dele se a pessoa
/// tocar em "Usar o Claude".
struct ExplicaView: View {
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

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
        EcraDoDescobrir(titulo: String(localized: "Explica-me isto"), tema: .explica) {
            VStack(alignment: .leading, spacing: 20) {
                if linhas.isEmpty && !aTrabalhar && explicacao == nil {
                    convite
                        .transition(.cartao)
                }

                HStack(spacing: 12) {
                    if CamaraDoTalao.disponivel {
                        Button { aFotografar = true } label: {
                            fonteDeImagem("Fotografar", simbolo: "camera.fill")
                        }
                        .buttonStyle(ToqueDeCartao())
                    }
                    PhotosPicker(selection: $fotoEscolhida, matching: .images) {
                        fonteDeImagem("Escolher da galeria", simbolo: "photo.on.rectangle")
                    }
                    .buttonStyle(ToqueDeCartao())
                }
                .disabled(aTrabalhar)

                if aTrabalhar {
                    HStack(spacing: 14) {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Tema.castanho)
                            .symbolEffect(.pulse, isActive: aTrabalhar)
                            .frame(width: 44, height: 44)
                            .background(Tema.cafe, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(linhas.isEmpty ? String(localized: "A ler o documento…") : String(localized: "A explicar…"))
                                .font(Tema.fonte(15, .semibold))
                                .foregroundStyle(Tema.tinta)
                            Text("Fica tudo no teu iPhone.")
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        Spacer(minLength: 0)
                        ProgressView().tint(Tema.castanho)
                    }
                    .padding(16)
                    .cartao()
                    .transition(.cartao)
                    .accessibilityElement(children: .combine)
                }

                if let erro {
                    Label(erro, systemImage: "exclamationmark.triangle.fill")
                        .font(Tema.fonte(14, .medium))
                        .foregroundStyle(Tema.negativo)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cartao(Tema.fundoNegativo)
                        .transition(.deslizarDeCima)
                }

                if let explicacao {
                    cartao(explicacao)
                        .transition(.cartao)
                }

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
            }
            .exigePlus(.explica)
            .entrada(0)

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.top, 1)
                Text("Nada sai do iPhone sem tu tocares em «Usar o Claude».")
                    .font(Tema.fonte(12))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Tema.tintaSuave)
            .entrada(1)
        }
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: explicacao)
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: aTrabalhar)
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: erro)
        .sensoryFeedback(.error, trigger: erro) { _, novo in novo != nil }
        .sensoryFeedback(.success, trigger: explicacao) { _, nova in nova != nil }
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
            erro = String(localized: "Não consegui ler texto nesta imagem. Tenta com mais luz e o documento direito.")
            return
        }
        guard ExplicadorDeDocumentos.noDispositivoDisponivel else { return }
        do {
            explicacao = try await ExplicadorDeDocumentos.explicarNoDispositivo(texto: texto)
        } catch {
            erro = String(localized: "Não consegui explicar este documento. O texto lido está abaixo.")
        }
    }

    private func explicarComClaude(chave: String) async {
        aTrabalhar = true
        erro = nil
        defer { aTrabalhar = false }
        do {
            explicacao = try await ExplicadorDeDocumentos.explicarComClaude(texto: texto, chave: chave)
        } catch {
            erro = String(localized: "O Claude não respondeu. Verifica a ligação e a chave em Perfil → Inteligência.")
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

    /// Antes de haver documento: o que isto faz, com exemplos.
    private var convite: some View {
        HStack(alignment: .center, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Uma carta, uma fatura, um contrato")
                    .font(Tema.fonte(18, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Fotografa e a Lume diz-te, em simples, o que diz e o que tens de fazer.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Ilustracao(tipo: .lupa, escala: 0.56)
                .padding(.trailing, -12)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    private func fonteDeImagem(_ titulo: LocalizedStringKey, simbolo: String) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: simbolo)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Tema.castanho)
                .frame(width: 42, height: 42)
                .background(Tema.cafe, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            Text(titulo)
                .font(Tema.fonte(15, .semibold))
                .foregroundStyle(Tema.tinta)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .cartao()
        .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
    }

    private func cartao(_ explicacao: Explicacao) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Legenda(explicacao.tipo.isEmpty ? String(localized: "Documento") : explicacao.tipo)
            Text(explicacao.resumo)
                .font(Tema.fonte(16, .medium))
                .foregroundStyle(Tema.tinta)
                .fixedSize(horizontal: false, vertical: true)
            if explicacao.valor != nil || explicacao.prazo != nil {
                HStack(spacing: 8) {
                    if let valor = explicacao.valor {
                        etiqueta(FormatadorDeMoeda.emEuros(valor), simbolo: "eurosign")
                    }
                    if let prazo = explicacao.prazo {
                        etiqueta(prazo, simbolo: "calendar")
                    }
                }
            }
            if !explicacao.oQueFazer.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Legenda("O que fazer")
                    PassosLigados(passos: explicacao.oQueFazer)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tema.superficie.opacity(0.75), in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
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
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Tema.superficie.opacity(0.75), in: Capsule())
    }

    private var textoReconhecido: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button {
                withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) { textoAberto.toggle() }
            } label: {
                HStack {
                    Legenda(String(localized: "Texto lido (\(linhas.count) linhas)"))
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tema.tintaFosca)
                        .rotationEffect(.degrees(textoAberto ? 180 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(textoAberto ? String(localized: "Mostra menos") : String(localized: "Mostra o texto todo"))
            Text(texto)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tinta)
                .lineLimit(textoAberto ? nil : 4)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 18)
        .cartao()
    }
}

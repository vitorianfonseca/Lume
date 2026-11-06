import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Importar o extrato do banco: o que o Apple Pay não apanha (MB Way,
/// Multibanco, transferências, débitos diretos, o cartão físico). Escolhe-se
/// o CSV, revê-se a lista — o que já está na Lume vem desmarcado — e
/// importa-se para uma conta. O ficheiro lê-se aqui e não sai do iPhone.
struct ImportarExtratoView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @Query(sort: \Transacao.data, order: .reverse) private var transacoes: [Transacao]

    private struct Candidata: Identifiable {
        let id = UUID()
        let linha: ImportadorDeExtratos.Linha
        let nomeDaCategoria: String?
        let jaRegistada: Bool
        var escolhida: Bool
    }

    @State private var escolherFicheiro = false
    @State private var candidatas: [Candidata] = []
    @State private var conta: Conta?
    @State private var erro: String?
    @State private var importados = 0

    private var escolhidas: [Candidata] { candidatas.filter(\.escolhida) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
                CabecalhoDeEcra(legenda: "Movimentos", titulo: "Importar extrato", aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")

                if candidatas.isEmpty {
                    explicacao
                } else {
                    resumo
                    lista
                }

                if let erro {
                    Label(erro, systemImage: "exclamationmark.circle")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.negativo)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 110)
        }
        .background(Tema.fundo)
        .safeAreaInset(edge: .bottom) {
            Group {
                if candidatas.isEmpty {
                    BotaoLume(titulo: String(localized: "Escolher ficheiro"), simbolo: "doc.badge.plus") { escolherFicheiro = true }
                } else {
                    BotaoLume(
                        titulo: escolhidas.count == 1
                            ? String(localized: "Importar 1 movimento")
                            : String(localized: "Importar \(escolhidas.count) movimentos"),
                        simbolo: "square.and.arrow.down"
                    ) { importar() }
                    .disabled(escolhidas.isEmpty)
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.vertical, 10)
            .background(Tema.fundo.opacity(0.95))
        }
        .fileImporter(
            isPresented: $escolherFicheiro,
            allowedContentTypes: [.commaSeparatedText, .tabSeparatedText, .plainText, .text]
        ) { resultado in
            if case .success(let url) = resultado { ler(url) }
        }
        .sensoryFeedback(.success, trigger: importados)
        .presentationDragIndicator(.visible)
        .onAppear { conta = conta ?? contas.first(where: \.principal) ?? contas.first }
    }

    // MARK: - Peças

    private var explicacao: some View {
        VStack(alignment: .leading, spacing: 14) {
            passo(1, "Na app ou no site do teu banco, abre os movimentos da conta.")
            passo(2, "Exporta-os em CSV (às vezes chama-se \"Excel\" ou \"Exportar\").")
            passo(3, "Escolhe aqui o ficheiro. Revês tudo antes de importar.")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }

    private func passo(_ numero: Int, _ texto: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(numero)")
                .font(Tema.fonte(13, .semibold))
                .foregroundStyle(Tema.ouro)
                .frame(width: 18)
            Text(texto)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tinta)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var resumo: some View {
        let repetidas = candidatas.filter(\.jaRegistada).count
        return VStack(alignment: .leading, spacing: 10) {
            Text(candidatas.count == 1
                 ? String(localized: "1 movimento no ficheiro")
                 : String(localized: "\(candidatas.count) movimentos no ficheiro"))
                .font(Tema.fonte(17, .semibold))
                .foregroundStyle(Tema.tinta)
            if repetidas > 0 {
                Text(repetidas == 1
                     ? String(localized: "1 já estava na Lume e ficou desmarcado.")
                     : String(localized: "\(repetidas) já estavam na Lume e ficaram desmarcados."))
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            }
            if contas.count > 1 {
                HStack {
                    Text("Conta")
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tinta)
                    Spacer()
                    Picker("Conta", selection: $conta) {
                        ForEach(contas) { Text($0.nome).tag(Conta?.some($0)) }
                    }
                    .tint(Tema.ouro)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao(Tema.bege)
    }

    private var lista: some View {
        VStack(spacing: 0) {
            ForEach($candidatas) { $candidata in
                Button {
                    candidata.escolhida.toggle()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: candidata.escolhida ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20))
                            .foregroundStyle(candidata.escolhida ? Tema.ouro : AnyShapeStyle(Tema.placeholder))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(candidata.linha.descricao)
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                                .lineLimit(1)
                            Text(detalhe(candidata))
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text((candidata.linha.tipo == .receita ? "+" : "−") + FormatadorDeMoeda.texto(candidata.linha.valor))
                            .font(Tema.fonte(15, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(candidata.linha.tipo == .receita ? Tema.positivo : Tema.tinta)
                    }
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .opacity(candidata.escolhida ? 1 : 0.55)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(candidata.escolhida ? [.isSelected] : [])
                if candidata.id != candidatas.last?.id {
                    Divider().overlay(Tema.separador)
                }
            }
        }
        .padding(.horizontal, 16)
        .cartao()
        .animation(Tema.Movimento.ou(Tema.Movimento.rapido, reduzir: reduzirMovimento), value: escolhidas.count)
    }

    private func detalhe(_ candidata: Candidata) -> String {
        let data = candidata.linha.data.formatted(.dateTime.day().month(.abbreviated).locale(FormatadorDeMoeda.localidade))
        if candidata.jaRegistada { return String(localized: "\(data) · Já registado") }
        return [data, candidata.nomeDaCategoria?.traduzido].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Ações

    private func ler(_ url: URL) {
        erro = nil
        let acesso = url.startAccessingSecurityScopedResource()
        defer { if acesso { url.stopAccessingSecurityScopedResource() } }
        do {
            let dados = try Data(contentsOf: url)
            let linhas = try ImportadorDeExtratos.ler(dados)
            let existentes = transacoes.map {
                ImportadorDeExtratos.Existente(data: $0.data, titulo: $0.loja ?? $0.descricao, valor: $0.valor, tipo: $0.tipo)
            }
            candidatas = linhas
                .sorted { $0.data > $1.data }
                .map { linha in
                    let repetida = ImportadorDeExtratos.eDuplicado(linha, entre: existentes)
                    let proposta = PropostaDeTransacao(
                        valor: linha.valor, tipo: linha.tipo, descricao: linha.descricao,
                        loja: linha.descricao, nomeDaCategoria: nil, data: linha.data
                    )
                    let categoria = HojeViewModel.categoriaSugerida(
                        para: proposta, textoOriginal: linha.descricao, categoriaDoInterpretador: nil, categorias: categorias
                    )
                    return Candidata(linha: linha, nomeDaCategoria: categoria, jaRegistada: repetida, escolhida: !repetida)
                }
        } catch ImportadorDeExtratos.Erro.semMovimentos {
            erro = String(localized: "O ficheiro não tem movimentos que eu consiga ler.")
        } catch {
            erro = String(localized: "Não reconheci este ficheiro. Tem de ser o CSV dos movimentos, com data, descrição e valor.")
        }
    }

    private func importar() {
        for candidata in escolhidas {
            let linha = candidata.linha
            contexto.insert(Transacao(
                valor: linha.valor,
                tipo: linha.tipo,
                descricao: linha.descricao,
                loja: linha.descricao,
                data: linha.data,
                categoria: categorias.first { $0.nome == candidata.nomeDaCategoria },
                conta: conta,
                origem: .extrato
            ))
        }
        try? contexto.save()
        importados += 1
        dismiss()
    }
}

#Preview {
    ImportarExtratoView()
        .modelContainer(ContentorDeDados.emMemoria())
}

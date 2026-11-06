import CoreTransferable
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Lista completa de movimentos, agrupada por dia, com pesquisa e apagar por swipe.
struct MovimentosView: View {
    /// Os filtros do ecrã 02: Todos · Despesas · Receitas.
    private enum Filtro: String, CaseIterable {
        case todos = "Todos"
        case despesas = "Despesas"
        case receitas = "Receitas"
    }

    @Environment(\.modelContext) private var contexto
    @Query(sort: \Transacao.data, order: .reverse) private var transacoes: [Transacao]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @State private var pesquisa = ""
    @State private var filtro = Filtro.todos
    /// Filtro por categoria, aberto pelo ícone à direita dos chips.
    @State private var categoriaFiltrada: String?
    @State private var transacaoAberta: Transacao?
    /// O detalhe de um movimento cresce a partir da sua linha.
    @Namespace private var espacoDoZoom
    @State private var transacaoEmEdicao: Transacao?
    /// O movimento à espera de confirmação para ser eliminado.
    @State private var transacaoAEliminar: Transacao?
    /// Conta as eliminações e as edições guardadas, para a vibração.
    @State private var eliminados = 0
    @State private var guardados = 0
    @State private var importarExtrato = false
    /// "Mudar categoria" na notificação de um pagamento: o movimento a
    /// abrir para editar, posto pela RaizView.
    @Binding var movimentoPedido: UUID?

    init(movimentoPedido: Binding<UUID?> = .constant(nil)) {
        _movimentoPedido = movimentoPedido
    }
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    /// Sem filtro nem pesquisa: só então o resumo do mês faz sentido.
    private var semFiltro: Bool {
        filtro == .todos && categoriaFiltrada == nil && pesquisa.isEmpty
    }

    private var filtradas: [Transacao] {
        transacoes.filter { transacao in
            let passaFiltro = switch filtro {
            case .todos: true
            case .despesas: transacao.tipo == .despesa
            case .receitas: transacao.tipo == .receita
            }
            guard passaFiltro else { return false }
            if let categoriaFiltrada, transacao.categoria?.nome != categoriaFiltrada {
                return false
            }
            guard !pesquisa.isEmpty else { return true }
            return transacao.descricao.localizedStandardContains(pesquisa)
                || (transacao.loja?.localizedStandardContains(pesquisa) ?? false)
                || (transacao.categoria?.nome.localizedStandardContains(pesquisa) ?? false)
                || (transacao.categoria?.nome.traduzido.localizedStandardContains(pesquisa) ?? false)
        }
    }

    // MARK: - Resumo do mês (o cartão areia do frame)

    private var doMes: [Transacao] {
        let calendario = Calendar.current
        return transacoes.filter { calendario.isDate($0.data, equalTo: .now, toGranularity: .month) }
    }

    private var despesasDoMes: Decimal {
        doMes.filter { $0.tipo == .despesa }.reduce(.zero) { $0 + $1.valor }
    }

    private var receitasDoMes: Decimal {
        doMes.filter { $0.tipo == .receita }.reduce(.zero) { $0 + $1.valor }
    }

    private var nomeDoMes: String {
        Date.now.formatted(.dateTime.month(.wide).locale(FormatadorDeMoeda.localidade)).capitalized
    }

    /// A legenda do cabeçalho é contexto, não slogan: "OUTUBRO · 23 MOVIMENTOS".
    private var legendaDoMes: String {
        let total = doMes.count
        return total == 1
            ? String(localized: "\(nomeDoMes) · 1 movimento")
            : String(localized: "\(nomeDoMes) · \(total) movimentos")
    }

    /// Já vêm ordenadas por data; o agrupamento preserva a ordem dentro de cada dia.
    private var porDia: [(dia: Date, transacoes: [Transacao])] {
        let calendario = Calendar.current
        return Dictionary(grouping: filtradas) { calendario.startOfDay(for: $0.data) }
            .sorted { $0.key > $1.key }
            .map { (dia: $0.key, transacoes: $0.value) }
    }

    var body: some View {
        // Lista plana como no frame: linhas sobre o fundo branco com
        // hairlines, cabeçalhos de dia discretos, swipe para apagar.
        List {
            Section {
                CabecalhoDeEcra(legenda: legendaDoMes, titulo: "Movimentos") {
                    BotaoRedondo(simbolo: "square.and.arrow.down", rotulo: String(localized: "Importar extrato do banco")) {
                        importarExtrato = true
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.top, 4)
                campoDePesquisa
                filtros
                if let categoriaFiltrada {
                    etiquetaDaCategoria(categoriaFiltrada)
                }
                // O resumo só quando se vê a lista toda; com filtro ou
                // pesquisa os números do mês não correspondem às linhas.
                if !doMes.isEmpty, semFiltro {
                    resumoDoMes
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 4, leading: Tema.margemDoEcra, bottom: 4, trailing: Tema.margemDoEcra))

            if filtradas.isEmpty {
                Section {
                    estadoVazio
                        .padding(.top, 12)
                        .transition(.opacity)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: Tema.margemDoEcra, bottom: 0, trailing: Tema.margemDoEcra))
            }

            ForEach(Array(porDia.enumerated()), id: \.element.dia) { indice, grupo in
                Section {
                    ForEach(grupo.transacoes) { transacao in
                        // Botão (e não só um gesto): afunda ao toque e o
                        // VoiceOver anuncia-o como tocável.
                        Button { transacaoAberta = transacao } label: {
                            LinhaDeTransacao(transacao: transacao, estilo: .extrato)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(EscalaAoTocar())
                        .origemDoZoom(transacao.id, em: espacoDoZoom)
                        .accessibilityHint("Abre o detalhe")
                            // Deslizar para editar ou eliminar; o toque
                            // longo dá as mesmas ações.
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button {
                                    transacaoAEliminar = transacao
                                } label: {
                                    Label("Eliminar", systemImage: "trash")
                                }
                                .tint(Tema.negativo)
                                Button {
                                    transacaoEmEdicao = transacao
                                } label: {
                                    Label("Editar", systemImage: "pencil")
                                }
                                .tint(Tema.douradoEscuro)
                            }
                            .contextMenu {
                                Button("Editar", systemImage: "pencil") { transacaoEmEdicao = transacao }
                                Button("Eliminar", systemImage: "trash", role: .destructive) {
                                    transacaoAEliminar = transacao
                                }
                            }
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 0, leading: Tema.margemDoEcra, bottom: 0, trailing: Tema.margemDoEcra))
                    }
                } header: {
                    // "Hoje, 1 outubro" com o saldo do dia, numa cápsula de
                    // vidro que fica presa no topo ao rolar — sem fundo, o
                    // cabeçalho preso sobrepunha-se às linhas.
                    HStack {
                        Text(titulo(para: grupo.dia))
                            .font(Tema.fonte(15, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .textCase(nil)
                        Spacer()
                        Text(saldoDoDia(grupo.transacoes))
                            .font(Tema.fonte(13, .medium))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                            .accessibilityLabel("Saldo do dia: \(saldoDoDia(grupo.transacoes))")
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.top, indice > 0 ? 14 : 4)
                    .listRowInsets(EdgeInsets(top: 0, leading: Tema.margemDoEcra - 8, bottom: 6, trailing: Tema.margemDoEcra - 8))
                }
            }

            if !transacoes.isEmpty {
                Section {
                    ShareLink(
                        item: csvDosMovimentos,
                        preview: SharePreview("Movimentos da Lume")
                    ) {
                        Label("Exportar movimentos (CSV)", systemImage: "square.and.arrow.up")
                            .font(Tema.fonte(13, .medium))
                            .textoDourado()
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 8, leading: Tema.margemDoEcra, bottom: 8, trailing: Tema.margemDoEcra))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Tema.fundo)
        // As linhas reorganizam-se ao filtrar; a pesquisa atualiza sem animar,
        // para escrever não engasgar a lista.
        .animation(Tema.Movimento.ou(Tema.Movimento.rapido, reduzir: reduzirMovimento), value: filtro)
        .animation(Tema.Movimento.ou(Tema.Movimento.rapido, reduzir: reduzirMovimento), value: categoriaFiltrada)
        .sensoryFeedback(.impact(weight: .medium), trigger: eliminados)
        .sensoryFeedback(.success, trigger: guardados)
        .sheet(isPresented: $importarExtrato) {
            ImportarExtratoView()
        }
        .task(id: movimentoPedido) {
            guard let id = movimentoPedido else { return }
            // Acabado de chegar pelo Atalho, pode demorar um instante a
            // aparecer na lista. Só no fim se limpa o pedido: limpá-lo
            // antes recomeçava (e cancelava) esta tarefa.
            for _ in 0..<6 {
                if let transacao = transacoes.first(where: { $0.id == id }) {
                    transacaoEmEdicao = transacao
                    break
                }
                try? await Task.sleep(for: .milliseconds(500))
            }
            movimentoPedido = nil
        }
        .sheet(item: $transacaoAberta) { transacao in
            MovimentoView(
                transacao: transacao,
                aoEditar: {
                    transacaoAberta = nil
                    transacaoEmEdicao = transacao
                },
                aoFechar: { transacaoAberta = nil }
            )
            .zoom(de: transacao.id, em: espacoDoZoom)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $transacaoEmEdicao) { transacao in
            CartaoDeConfirmacaoView(
                proposta: PropostaDeTransacao(de: transacao),
                categorias: categorias,
                titulo: "EDITAR MOVIMENTO",
                textoDeConfirmacao: "Guardar",
                aoConfirmar: { proposta in
                    transacao.aplicar(proposta, categorias: categorias)
                    try? contexto.save()
                    guardados += 1
                    transacaoEmEdicao = nil
                },
                aoCancelar: { transacaoEmEdicao = nil },
                aoEliminar: {
                    transacaoEmEdicao = nil
                    eliminar(transacao)
                },
                conta: transacao.conta,
                aoEscolherConta: { transacao.conta = $0 }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .confirmationDialog(
            "Eliminar este movimento?",
            isPresented: Binding(
                get: { transacaoAEliminar != nil },
                set: { if !$0 { transacaoAEliminar = nil } }
            ),
            titleVisibility: .visible,
            presenting: transacaoAEliminar
        ) { transacao in
            Button("Eliminar", role: .destructive) { eliminar(transacao) }
            Button("Cancelar", role: .cancel) { transacaoAEliminar = nil }
        } message: { transacao in
            Text("\(transacao.loja ?? transacao.descricao) · \(FormatadorDeMoeda.texto(transacao.valor)). Não é possível desfazer.")
        }
    }

    /// A etiqueta da categoria filtrada, com um toque para a tirar —
    /// assim o filtro nunca fica escondido atrás do ícone.
    private func etiquetaDaCategoria(_ nome: String) -> some View {
        Button {
            categoriaFiltrada = nil
        } label: {
            HStack(spacing: 6) {
                Text(nome.traduzido)
                    .font(Tema.fonte(12, .semibold))
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(Tema.ouro)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Tema.areia, in: Capsule())
            // Alvo de 44 pt sem engordar a etiqueta.
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EscalaAoTocar())
        .transition(.deslizarDeCima)
        .accessibilityLabel("Filtro: \(nome.traduzido). Toca para remover.")
    }

    /// A fila de filtros: o seletor segmentado da app e, ao lado, o filtro
    /// por categoria num botão redondo (nunca um ícone solto).
    private var filtros: some View {
        HStack(spacing: 10) {
            SeletorSegmentado(
                opcoes: Filtro.allCases,
                escolhida: $filtro,
                titulo: \.rawValue
            )
            Menu {
                Picker("Categoria", selection: $categoriaFiltrada) {
                    Text("Todas as categorias").tag(String?.none)
                    ForEach(categorias) { categoria in
                        Text(categoria.nome.traduzido).tag(String?.some(categoria.nome))
                    }
                }
            } label: {
                // A mesma altura do seletor ao lado (38), com alvo de 44.
                Image(systemName: categoriaFiltrada == nil ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(categoriaFiltrada == nil ? AnyShapeStyle(Tema.tinta) : Tema.ouro)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 38, height: 38)
                    .background(categoriaFiltrada == nil ? Tema.bege : Tema.areia, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Filtrar por categoria")
            .accessibilityValue(categoriaFiltrada?.traduzido ?? String(localized: "Todas as categorias"))
        }
        // Dentro de uma linha de List, só com .borderless é que cada
        // botão recebe o toque individualmente.
        .buttonStyle(.borderless)
    }

    /// Saldo do mês: receitas menos despesas.
    private var saldoDoMes: Decimal { receitasDoMes - despesasDoMes }

    /// O resumo do mês em três colunas com nome — "Despesas · Receitas ·
    /// Saldo", as mesmas palavras dos filtros. Era uma linha de setas
    /// ("↓ 1 059,76 € · ↑ 1 450,00 €  +390,24 €") que ninguém sabia ler.
    /// Os números completos vivem no Resumo; aqui é só contexto.
    private var resumoDoMes: some View {
        VStack(alignment: .leading, spacing: 10) {
            // O mês já está no cabeçalho; aqui basta dizer de que período é.
            Legenda(String(localized: "Este mês"))
            // Lado a lado quando cabe; com letra grande, uma por linha.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    colunaDoResumo(String(localized: "Despesas"), texto: FormatadorDeMoeda.texto(despesasDoMes), valor: despesasDoMes)
                    colunaDoResumo(String(localized: "Receitas"), texto: FormatadorDeMoeda.texto(receitasDoMes), valor: receitasDoMes)
                    colunaDoResumo(String(localized: "Saldo"), texto: comSinal(saldoDoMes), valor: saldoDoMes, destaque: true)
                }
                VStack(alignment: .leading, spacing: 8) {
                    linhaDoResumo(String(localized: "Despesas"), texto: FormatadorDeMoeda.texto(despesasDoMes), valor: despesasDoMes)
                    linhaDoResumo(String(localized: "Receitas"), texto: FormatadorDeMoeda.texto(receitasDoMes), valor: receitasDoMes)
                    linhaDoResumo(String(localized: "Saldo"), texto: comSinal(saldoDoMes), valor: saldoDoMes, destaque: true)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe(raio: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(nomeDoMes): despesas \(FormatadorDeMoeda.texto(despesasDoMes)), receitas \(FormatadorDeMoeda.texto(receitasDoMes)), saldo \(comSinal(saldoDoMes))"
        )
    }

    private func colunaDoResumo(_ titulo: String, texto: String, valor: Decimal, destaque: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(titulo)
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
            Text(texto)
                .font(Tema.fonte(15, destaque ? .semibold : .medium))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .numeroAnimado(valor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func linhaDoResumo(_ titulo: String, texto: String, valor: Decimal, destaque: Bool = false) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
            Spacer(minLength: 8)
            Text(texto)
                .font(Tema.fonte(15, destaque ? .semibold : .medium))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .numeroAnimado(valor)
        }
    }

    /// Sem linhas: o vazio diz porquê e, quando a culpa é de um filtro ou
    /// da pesquisa, dá logo a saída — antes dizia "Regista o primeiro"
    /// mesmo com movimentos escondidos pelo filtro "Receitas".
    @ViewBuilder
    private var estadoVazio: some View {
        if transacoes.isEmpty {
            EstadoVazio(
                ilustracao: .carteira,
                titulo: String(localized: "Sem movimentos"),
                texto: String(localized: "Toca no + da barra para registar o primeiro.")
            )
        } else {
            VStack(spacing: 4) {
                EstadoVazio(
                    ilustracao: .lupa,
                    titulo: String(localized: "Nada encontrado"),
                    texto: pesquisa.isEmpty
                        ? String(localized: "Nenhum movimento com estes filtros.")
                        : String(localized: "Tenta outra palavra: loja, descrição ou categoria.")
                )
                BotaoLume(titulo: "Limpar filtros", estilo: .texto) {
                    pesquisa = ""
                    filtro = .todos
                    categoriaFiltrada = nil
                }
            }
        }
    }

    /// "+12,00 €", "−32,04 €" ou "0,00 €", sempre com o menos tipográfico.
    private func comSinal(_ valor: Decimal) -> String {
        let texto = FormatadorDeMoeda.textoAbsoluto(valor)
        if valor > .zero { return "+\(texto)" }
        if valor < .zero { return "\u{2212}\(texto)" }
        return texto
    }

    /// Saldo real do dia à direita do cabeçalho: receitas menos despesas
    /// só das linhas visíveis desse dia ("−13,30 €").
    private func saldoDoDia(_ transacoes: [Transacao]) -> String {
        let saldo = transacoes.reduce(Decimal.zero) { total, transacao in
            transacao.tipo == .receita ? total + transacao.valor : total - transacao.valor
        }
        return comSinal(saldo)
    }

    /// Campo de pesquisa no estilo dos cartões do frame: cápsula branca
    /// com contorno fino.
    private var campoDePesquisa: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tintaSuave)
            TextField(
                text: $pesquisa,
                // As mesmas palavras do estado vazio: loja, descrição, categoria.
                prompt: Text("Pesquisar loja, descrição ou categoria").foregroundStyle(Tema.placeholder)
            ) {
                Text("Pesquisar")
            }
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !pesquisa.isEmpty {
                Button {
                    pesquisa = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Limpar pesquisa")
                .transition(.opacity)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 2)
        .frame(height: 48)
        .cartao(raio: 16)
        .buttonStyle(.borderless)
    }

    private func titulo(para dia: Date) -> String {
        let calendario = Calendar.current
        let diaEMes = "\(dia.formatted(.dateTime.day().locale(FormatadorDeMoeda.localidade))) \(dia.formatted(.dateTime.month(.wide).locale(FormatadorDeMoeda.localidade)))"
        if calendario.isDateInToday(dia) { return String(localized: "Hoje, \(diaEMes)") }
        if calendario.isDateInYesterday(dia) { return String(localized: "Ontem, \(diaEMes)") }
        let semana = dia.formatted(.dateTime.weekday(.wide).locale(FormatadorDeMoeda.localidade))
        return "\(semana.prefix(1).uppercased() + semana.dropFirst()), \(diaEMes)"
    }

    private func eliminar(_ transacao: Transacao) {
        transacaoAEliminar = nil
        eliminados += 1
        withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) {
            contexto.delete(transacao)
            try? contexto.save()
        }
    }

    // MARK: - Exportação

    /// CSV à portuguesa: separador ';' e vírgula decimal, como o Excel cá espera.
    private var csvDosMovimentos: MovimentosCSV {
        var linhas = ["data;tipo;descricao;loja;categoria;conta;origem;valor"]
        for transacao in transacoes {
            let campos = [
                transacao.data.formatted(.iso8601.year().month().day()),
                transacao.tipo.rawValue,
                transacao.descricao,
                transacao.loja ?? "",
                transacao.categoria?.nome ?? "",
                transacao.conta?.nome ?? "",
                transacao.origem.rawValue,
                "\(transacao.valor)".replacingOccurrences(of: ".", with: ","),
            ].map(escapar)
            linhas.append(campos.joined(separator: ";"))
        }
        return MovimentosCSV(texto: linhas.joined(separator: "\n"))
    }

    private func escapar(_ campo: String) -> String {
        guard campo.contains(";") || campo.contains("\"") || campo.contains("\n") else {
            return campo
        }
        return "\"\(campo.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}

/// Ficheiro CSV partilhável via ShareLink.
private struct MovimentosCSV: Transferable {
    let texto: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { csv in
            Data(csv.texto.utf8)
        }
        .suggestedFileName("lume-movimentos.csv")
    }
}

#Preview {
    MovimentosView()
        .modelContainer(ContentorDeDados.emMemoria())
}

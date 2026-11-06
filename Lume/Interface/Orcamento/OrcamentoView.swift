import SwiftUI
import SwiftData

/// O Planear do Figma (ecrãs 08 e 09): Orçamentos, com o orçamento do mês
/// e os limites por categoria; Objetivos, com o total reservado e os planos
/// de poupança; e Dívidas, com o plano para sair delas. O título é sempre "Planear":
/// é o seletor que diz onde se está.
struct OrcamentoView: View {
    private enum Segmento: String, CaseIterable {
        case orcamentos = "Orçamentos"
        case objetivos = "Objetivos"
        case dividas = "Dívidas"
    }

    @Environment(\.modelContext) private var contexto
    @Query private var definicoes: [DefinicoesDoMes]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var transacoes: [Transacao]
    @Query(sort: \Meta.nome) private var metas: [Meta]
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]

    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento

    @State private var segmento: Segmento
    /// A mesma conta do Resumo: gasto, reservado e disponível batem certo.
    @State private var calculoDoDia = HojeViewModel()
    @State private var mostrarSegundaOpiniao = false

    /// O arranque nos Objetivos serve as pré-visualizações.
    init(mostrarObjetivos: Bool = false) {
        self.segmento = mostrarObjetivos ? .objetivos : .orcamentos
    }
    @State private var mostrarEditarLimites = false
    @State private var mostrarDivisao = false
    @State private var mostrarNovoObjetivo = false
    @State private var mostrarSimulador = false
    @State private var metaEmDetalhe: Meta?
    @State private var metaAReforcar: Meta?
    @State private var mostrarMesesAnteriores = false
    @State private var categoriaEmDetalhe: Categoria?
    /// Os detalhes de objetivos e limites crescem a partir do seu cartão.
    @Namespace private var espacoDoZoom

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
                VStack(alignment: .leading, spacing: 12) {
                    CabecalhoDeEcra(
                        legenda: Date.now.formatted(.dateTime.month(.wide).year().locale(FormatadorDeMoeda.localidade)),
                        titulo: "Planear"
                    ) {
                        BotaoDeExplicacao(titulo: "Planear", pontos: [
                            PontoDeExplicacao("chart.pie", "Dividir o rendimento", "Reparte o que recebes pelas categorias e pela poupança. A Lume pode propor a divisão."),
                            PontoDeExplicacao("sparkle.magnifyingglass", "Vale a pena comprar?", "Vê o peso de uma compra no teu mês antes de a fazeres."),
                            PontoDeExplicacao("chart.bar", "O traço na barra", "Marca o dia do mês em que estás. Barra à frente do traço: estás a gastar mais depressa do que o mês passa."),
                            PontoDeExplicacao("hand.tap", "Toca numa categoria", "Abre os movimentos do mês dessa categoria."),
                        ])
                    }

                    SeletorSegmentado(
                        opcoes: Segmento.allCases,
                        escolhida: $segmento,
                        titulo: \.rawValue
                    )
                }

                // O conteúdo desliza ao trocar de segmento (transição curta);
                // com "Reduzir movimento", só desvanece.
                Group {
                    switch segmento {
                    case .orcamentos: orcamentos
                    case .objetivos: objetivos
                    case .dividas: DividasView(rendimentoDoMes: rendimentoDoMes)
                    }
                }
                .transition(reduzirMovimento ? .opacity : .asymmetric(
                    insertion: .move(edge: segmento == .orcamentos ? .leading : .trailing).combined(with: .opacity),
                    removal: .opacity
                ))
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, Tema.Espaco.fundoDoEcra)
        }
        .background(Tema.fundo)
        .onAppear(perform: prepararParaCapturas)
        .sheet(isPresented: $mostrarDivisao) {
            DividirRendimentoView(valor: rendimentoDoMes)
        }
        .sheet(isPresented: $mostrarEditarLimites) {
            EditarLimitesView(categorias: categorias)
        }
        .sheet(isPresented: $mostrarSimulador) {
            SimuladorDePoupancaView()
        }
        .sheet(isPresented: $mostrarNovoObjetivo) {
            FormularioDeObjetivo(meta: nil)
        }
        .sheet(item: $metaEmDetalhe) { meta in
            DetalheDoObjetivo(meta: meta, poupancaPorObjetivo: poupancaPorObjetivo)
                .zoom(de: meta.id, em: espacoDoZoom)
        }
        .sheet(item: $metaAReforcar) { meta in
            ReforcoDeObjetivo(meta: meta)
        }
        .sheet(isPresented: $mostrarMesesAnteriores) {
            MesesAnterioresView()
        }
        .sheet(item: $categoriaEmDetalhe) { categoria in
            DetalheDoLimiteView(categoria: categoria, transacoes: transacoes)
                .zoom(de: categoria.id, em: espacoDoZoom)
        }
        .sheet(isPresented: $mostrarSegundaOpiniao) {
            if let dia {
                // O mesmo "disponível" do Resumo e do Planear.
                SegundaOpiniaoView(
                    disponivelDoMes: dia.disponivelAgora,
                    diasRestantes: dia.diasRestantes
                )
            } else {
                SegundaOpiniaoView(disponivelDoMes: .zero, diasRestantes: 1)
            }
        }
    }

    // MARK: - A conta do mês (partilhada com o Resumo)

    /// O dia calculado pela mesma ponte do Resumo; `nil` sem rendimento.
    private var dia: CalculadoraDoDia.Dia? {
        let resultado = calculoDoDia.resultadoDoDia(
            transacoes: transacoes,
            recorrentes: recorrentes,
            definicoes: definicoes
        )
        if case .calculado(let dia) = resultado { return dia }
        return nil
    }

    private var definicoesDoMes: DefinicoesDoMes? {
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        let mes = calendario.component(.month, from: .now)
        return definicoes.first { $0.ano == ano && $0.mes == mes }
    }

    /// "-segmento dividas" (ou "objetivos") abre esse separador e "-dividasDeTeste" cria três
    /// exemplos — só para capturas.
    private func prepararParaCapturas() {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "segmento") {
        case "dividas": segmento = .dividas
        case "objetivos": segmento = .objetivos
        default: break
        }
        guard CommandLine.arguments.contains("-dividasDeTeste"),
              (try? contexto.fetchCount(FetchDescriptor<Divida>())) == 0 else { return }
        contexto.insert(Divida(nome: "Cartão do banco", tipo: .cartao, saldo: 1_200, taxaAnual: Decimal(string: "0.18")!, prestacao: 60, diaDoMes: 8))
        contexto.insert(Divida(nome: "Crédito do carro", tipo: .credito, saldo: 6_500, taxaAnual: Decimal(string: "0.075")!, prestacao: 180, diaDoMes: 15))
        contexto.insert(Divida(nome: "Telemóvel", tipo: .fracionado, saldo: 400, taxaAnual: 0, prestacao: 50, diaDoMes: 1, precoOriginal: 599, prestacoesEmFalta: 8))
        contexto.insert(Divida(nome: "Sofá", tipo: .fracionado, saldo: 300, taxaAnual: 0, prestacao: 75, diaDoMes: 20, precoOriginal: 299, prestacoesEmFalta: 4))
        try? contexto.save()
        #endif
    }

    private var rendimentoDoMes: Decimal {
        definicoesDoMes?.rendimentoEsperado ?? .zero
    }

    /// Onde o mês vai (0…1), para o traço "hoje" na barra.
    private var fracaoDoMes: Double {
        let calendario = Calendar.current
        let dias = calendario.range(of: .day, in: .month, for: .now)?.count ?? 30
        return Double(calendario.component(.day, from: .now)) / Double(dias)
    }

    private var nomeDoMes: String {
        Date.now.formatted(.dateTime.month(.wide).locale(FormatadorDeMoeda.localidade)).lowercased()
    }

    private var gastoDoMesTotal: Decimal {
        let calendario = Calendar.current
        return transacoes
            .filter { $0.tipo == .despesa && calendario.isDate($0.data, equalTo: .now, toGranularity: .month) }
            .reduce(.zero) { $0 + $1.valor }
    }

    private var comOrcamento: [Categoria] { categorias.filter { $0.limite(em: .now) != nil } }

    // MARK: - Orçamentos (ecrã 08)

    @ViewBuilder
    private var orcamentos: some View {
        cartaoDoMes
            .entrada(0)

        // As duas ferramentas, cada uma a dizer o que faz: dividir o
        // rendimento é a principal (mexe no orçamento); "Vale a pena?" é
        // uma consulta e fica por baixo, mais discreta.
        ferramentas
            .entrada(1)

        Group {
            if comOrcamento.isEmpty {
                VStack(spacing: 14) {
                    EstadoVazio(
                        ilustracao: .graficos,
                        titulo: String(localized: "Sem limites definidos"),
                        texto: String(localized: "Supermercado, casa, lazer…")
                    )
                    BotaoLume(titulo: "Definir limites", simbolo: "slider.horizontal.3", estilo: .secundario) {
                        mostrarEditarLimites = true
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    // O "Editar" vive junto dos limites que edita, com alvo de toque a sério.
                    HStack(alignment: .center) {
                        Text("Limites por categoria")
                            .font(Tema.fonte(22, .bold))
                            .tracking(-0.3)
                            .foregroundStyle(Tema.tinta)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        BotaoPequeno(titulo: "Editar", simbolo: "slider.horizontal.3") {
                            mostrarEditarLimites = true
                        }
                        .accessibilityLabel("Editar limites")
                    }

                    // Uma só lista agrupada, como no Perfil: linhas separadas por filetes.
                    VStack(spacing: 0) {
                        ForEach(comOrcamento) { categoria in
                            Button { categoriaEmDetalhe = categoria } label: {
                                LinhaDeOrcamento(categoria: categoria, gasto: gastoDoMes(em: categoria))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .origemDoZoom(categoria.id, em: espacoDoZoom)
                            .accessibilityHint("Abre os movimentos desta categoria")
                            if categoria.persistentModelID != comOrcamento.last?.persistentModelID {
                                Divider().overlay(Tema.separador)
                                    .padding(.leading, 50)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                    .cartao()
                }
                .padding(.top, 6)
            }
        }
        .entrada(2)

        insights
            .entrada(3)

        Button { mostrarMesesAnteriores = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(width: 20)
                Text("Meses anteriores")
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tinta)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.placeholder)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .contentShape(Rectangle())
            .cartao()
        }
        .buttonStyle(EscalaAoTocar())
        .accessibilityHint("Abre o resumo dos meses já fechados")
        .entrada(4)
    }

    /// "Dividir o rendimento" e "Vale a pena?" como linhas com uma frase a
    /// explicar cada uma — dois botões iguais lado a lado não diziam o que faziam.
    private var ferramentas: some View {
        VStack(spacing: 0) {
            LinhaDeFerramenta(
                simbolo: "chart.pie.fill",
                titulo: String(localized: "Dividir o rendimento"),
                texto: String(localized: "Pelas categorias e pela poupança."),
                destaque: true
            ) { mostrarDivisao = true }
            Divider().overlay(Tema.separador)
                .padding(.leading, 62)
            LinhaDeFerramenta(
                simbolo: "sparkle.magnifyingglass",
                titulo: String(localized: "Vale a pena comprar?"),
                texto: String(localized: "O peso de uma compra no teu mês.")
            ) { mostrarSegundaOpiniao = true }
        }
        .cartao()
    }

    /// O cartão do mês: rótulo, orçamento, barra com o traço de hoje e a
    /// conta à vista — gasto + reservado + disponível = orçamento.
    private var cartaoDoMes: some View {
        VStack(alignment: .leading, spacing: 10) {
            Legenda(String(localized: "Orçamento de \(nomeDoMes)"))

            HStack(alignment: .center) {
                ValorEmEuros(valor: rendimentoDoMes, tamanho: 36)
                    .numeroAnimado(rendimentoDoMes)
                Spacer(minLength: 8)
                Ilustracao(tipo: .graficos, escala: 0.42)
            }

            if let dia {
                BarraDeProgresso(fracao: fracao(dia.gastoDoMes, de: rendimentoDoMes), comEstado: true, marcador: fracaoDoMes)
                    .padding(.vertical, 3)

                Text(resumoDeUtilizacao(dia))
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)

                Divider().overlay(Tema.separador)
                    .padding(.vertical, 2)

                HStack(alignment: .top, spacing: 8) {
                    parcela(String(localized: "Gasto"), dia.gastoDoMes)
                    parcela(String(localized: "Reservado"), dia.reservado)
                    parcela(
                        String(localized: "Disponível"),
                        dia.disponivelAgora,
                        cor: dia.disponivelAgora < .zero ? Tema.negativo : Tema.tinta
                    )
                }
            } else {
                // Sem orçamento não há conta a mostrar: a ação fica aqui mesmo.
                Text("Quanto tens para gastar este mês?")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
                BotaoLume(titulo: "Definir orçamento", simbolo: "plus") {
                    mostrarEditarLimites = true
                }
                .padding(.top, 4)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }

    private func parcela(_ titulo: String, _ valor: Decimal, cor: Color = Tema.tinta) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(titulo)
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
            Text(FormatadorDeMoeda.texto(valor))
                .font(Tema.fonte(14, .semibold))
                .monospacedDigit()
                .foregroundStyle(cor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .numeroAnimado(valor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(titulo): \(FormatadorDeMoeda.falado(valor))")
    }

    private func resumoDeUtilizacao(_ dia: CalculadoraDoDia.Dia) -> String {
        let calendario = Calendar.current
        let dias = calendario.range(of: .day, in: .month, for: .now)?.count ?? 30
        let hoje = calendario.component(.day, from: .now)
        let percentagem = Int((fracao(dia.gastoDoMes, de: rendimentoDoMes) * 100).rounded())
        return String(localized: "\(percentagem)% gasto · hoje é dia \(hoje) de \(dias)")
    }

    private func fracao(_ parte: Decimal, de todo: Decimal) -> Double {
        guard todo > .zero else { return 0 }
        return (parte as NSDecimalNumber).doubleValue / (todo as NSDecimalNumber).doubleValue
    }

    // MARK: - Insights (contas feitas pela app, sem IA)

    /// Gasto do mês passado até ao mesmo dia — comparação justa.
    private var gastoDoMesPassadoAteHoje: Decimal {
        let calendario = Calendar.current
        guard let mesPassado = calendario.date(byAdding: .month, value: -1, to: .now) else { return .zero }
        let diaDeHoje = calendario.component(.day, from: .now)
        return transacoes
            .filter {
                $0.tipo == .despesa
                    && calendario.isDate($0.data, equalTo: mesPassado, toGranularity: .month)
                    && calendario.component(.day, from: $0.data) <= diaDeHoje
            }
            .reduce(.zero) { $0 + $1.valor }
    }

    /// A categoria que mais cresceu face ao mês passado (mesmo dia a dia).
    private var categoriaQueMaisCresce: (nome: String, diferenca: Decimal)? {
        let calendario = Calendar.current
        guard let mesPassado = calendario.date(byAdding: .month, value: -1, to: .now) else { return nil }
        let diaDeHoje = calendario.component(.day, from: .now)

        let crescimentos = categorias.compactMap { categoria -> (String, Decimal)? in
            let agora = gastoDoMes(em: categoria)
            let antes = transacoes
                .filter {
                    $0.tipo == .despesa
                        && $0.categoria?.persistentModelID == categoria.persistentModelID
                        && calendario.isDate($0.data, equalTo: mesPassado, toGranularity: .month)
                        && calendario.component(.day, from: $0.data) <= diaDeHoje
                }
                .reduce(Decimal.zero) { $0 + $1.valor }
            let diferenca = agora - antes
            return diferenca > .zero ? (categoria.nome, diferenca) : nil
        }
        guard let maior = crescimentos.max(by: { $0.1 < $1.1 }) else { return nil }
        return (maior.0, maior.1)
    }

    /// Média diária dos últimos 7 dias.
    private var mediaDosUltimosSeteDias: Decimal {
        let calendario = Calendar.current
        guard let inicio = calendario.date(byAdding: .day, value: -6, to: calendario.startOfDay(for: .now)) else { return .zero }
        let total = transacoes
            .filter { $0.tipo == .despesa && $0.data >= inicio }
            .reduce(Decimal.zero) { $0 + $1.valor }
        return (total / 7).arredondadoACentimos()
    }

    /// O cartão de tendências: comparações deterministas, no tom da Lume.
    @ViewBuilder
    private var insights: some View {
        let atual = gastoDoMesTotal
        let passado = gastoDoMesPassadoAteHoje

        if passado > .zero || atual > .zero {
            VStack(alignment: .leading, spacing: 8) {
                Legenda("Tendências")

                // Cada tendência é um dado: rótulo à esquerda, valor à direita.
                if passado > .zero {
                    let diferenca = atual - passado
                    linhaDeTendencia(
                        String(localized: "Face ao mês passado"),
                        diferenca <= .zero ? "−\(FormatadorDeMoeda.texto(-diferenca))" : "+\(FormatadorDeMoeda.texto(diferenca))"
                    )
                }

                if let crescimento = categoriaQueMaisCresce {
                    linhaDeTendencia(
                        String(localized: "Onde mais cresces"),
                        "\(crescimento.nome.traduzido) +\(FormatadorDeMoeda.texto(crescimento.diferenca))"
                    )
                }

                linhaDeTendencia(
                    String(localized: "Média diária, 7 dias"),
                    FormatadorDeMoeda.texto(mediaDosUltimosSeteDias)
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .cartao(Tema.bege)
            .accessibilityElement(children: .combine)
        }
    }

    private func linhaDeTendencia(_ rotulo: String, _ valor: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(rotulo)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
            Spacer(minLength: 12)
            Text(verbatim: valor)
                .font(Tema.fonte(13, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private func gastoDoMes(em categoria: Categoria) -> Decimal {
        let calendario = Calendar.current
        return transacoes
            .filter { transacao in
                transacao.tipo == .despesa
                    && transacao.categoria?.persistentModelID == categoria.persistentModelID
                    && calendario.isDate(transacao.data, equalTo: .now, toGranularity: .month)
            }
            .reduce(.zero) { $0 + $1.valor }
    }

    // MARK: - Objetivos (ecrã 09)

    private var totalReservado: Decimal {
        metas.reduce(.zero) { $0 + $1.valorPoupado }
    }

    /// A parte da poupança planeada do mês que cabe a cada objetivo ainda
    /// por cumprir (dividida em partes iguais) — a base do "no ritmo".
    private var poupancaPorObjetivo: Decimal {
        let porCumprir = metas.filter { $0.valorPoupado < $0.valorAlvo }.count
        guard porCumprir > 0 else { return .zero }
        return (definicoesDoMes?.poupancaPlaneada ?? .zero) / Decimal(porCumprir)
    }

    @ViewBuilder
    private var objetivos: some View {
        if metas.isEmpty {
            // Sem objetivos, o resumo "0 € para os teus 0 objetivos" não diz
            // nada: fica só o convite, com a ação logo por baixo.
            EstadoVazio(
                ilustracao: .frasco,
                titulo: String(localized: "Ainda sem objetivos"),
                texto: String(localized: "Uma viagem, uma almofada, um portátil novo…")
            )
            .padding(.top, 8)
            .entrada(0)
        } else {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 8) {
                    Legenda("Já reservaste")
                    ValorEmEuros(valor: totalReservado, tamanho: 35, peso: .medium)
                        .numeroAnimado(totalReservado)
                    Text(metas.count == 1 ? String(localized: "para o teu objetivo") : String(localized: "para os teus \(metas.count) objetivos"))
                        .font(Tema.fonte(12, .medium))
                        .foregroundStyle(Tema.tintaSuave)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Ilustracao(tipo: .frasco, escala: 0.5)
            }
            .padding(20)
            .cartaoCafe()
            .entrada(0)
        }

        ForEach(Array(metas.enumerated()), id: \.element.persistentModelID) { indice, meta in
            CartaoDeObjetivo(
                meta: meta,
                ritmo: RitmoDoObjetivo(meta: meta, poupancaPorObjetivo: poupancaPorObjetivo),
                aoAbrir: { metaEmDetalhe = meta },
                aoReforcar: { metaAReforcar = meta }
            )
            .origemDoZoom(meta.id, em: espacoDoZoom)
            // Um objetivo novo cresce para o lugar; um eliminado encolhe.
            .transition(.cartao)
            .entrada(indice + 1)
        }
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: metas.count)

        VStack(spacing: 10) {
            BotaoLume(titulo: "Criar objetivo", simbolo: "plus") {
                mostrarNovoObjetivo = true
            }
            // "Para ter 20 000 € aos 30, quanto ponho de parte por mês?"
            BotaoLume(titulo: "Quanto preciso de poupar?", simbolo: "function", estilo: .secundario) {
                mostrarSimulador = true
            }
        }
        .padding(.top, 4)
        .entrada(min(metas.count + 1, 4))
    }
}

// MARK: - Peças do Planear

/// Uma ferramenta do Planear: ícone, nome e uma frase a dizer o que faz.
/// A principal tem o ícone dourado; a outra fica em tons neutros.
private struct LinhaDeFerramenta: View {
    let simbolo: String
    let titulo: String
    let texto: String
    var destaque = false
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            HStack(spacing: 14) {
                Image(systemName: simbolo)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(destaque ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
                    .frame(width: 36, height: 36)
                    .background(destaque ? Tema.areia : Tema.bege, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo)
                        .font(Tema.fonte(15, destaque ? .semibold : .medium))
                        .foregroundStyle(Tema.tinta)
                    Text(texto)
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.placeholder)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(EscalaAoTocar())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// Um botão de apoio pequeno (pílula areia com texto dourado), para ações
/// dentro de cartões e ao lado de títulos — "Editar", "Reforçar". 40 pt de
/// altura: lê-se como secundário sem ficar abaixo de um alvo confortável.
private struct BotaoPequeno: View {
    let titulo: String
    var simbolo: String?
    let acao: () -> Void

    var body: some View {
        Button(action: acao) {
            HStack(spacing: 5) {
                if let simbolo {
                    Image(systemName: simbolo)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(titulo.traduzido)
                    .font(Tema.fonte(13, .semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
        }
        .buttonStyle(EstiloDeBotaoLume(estilo: .secundario))
    }
}

// MARK: - Ritmo de um objetivo

/// Prazo e ritmo de um objetivo: quanto falta, quanto é preciso por mês
/// até ao prazo e se se está no ritmo.
///
/// Regra do estado: o `Meta` não guarda a data de início nem o histórico
/// de reforços, por isso não dá para comparar com uma linha reta desde o
/// início. Em vez disso, compara-se o que é preciso por mês até ao prazo
/// com a parte da poupança planeada do mês que cabe a este objetivo
/// (a poupança dividida pelos objetivos por cumprir). Se chega, está
/// "no ritmo"; se não chega (ou o prazo já passou), está "atrasado".
private struct RitmoDoObjetivo {
    enum Estado {
        case concluido, noRitmo, atrasado, semPrazo

        var titulo: String {
            switch self {
            case .concluido: String(localized: "Concluído")
            case .noRitmo: String(localized: "No ritmo")
            case .atrasado: String(localized: "Atrasado")
            case .semPrazo: String(localized: "Sem prazo")
            }
        }
    }

    let falta: Decimal
    /// Meses até ao prazo, contando o atual (pelo menos 1).
    let meses: Int?
    let porMes: Decimal?
    let prazo: Date?
    let estado: Estado

    init(meta: Meta, poupancaPorObjetivo: Decimal, hoje: Date = .now, calendario: Calendar = .current) {
        let falta = max(meta.valorAlvo - meta.valorPoupado, .zero)
        self.falta = falta
        prazo = meta.dataLimite
        var meses: Int?
        if let prazo = meta.dataLimite {
            let inicio = calendario.dateInterval(of: .month, for: hoje)?.start ?? hoje
            let diferenca = calendario.dateComponents([.month], from: inicio, to: prazo).month ?? 0
            meses = max(diferenca + 1, 1)
        }
        self.meses = meses
        let porMes = meses.map { AjusteDaDivisao.arredondarParaCima(falta / Decimal($0)) }
        self.porMes = porMes

        if falta <= .zero {
            estado = .concluido
        } else if let prazo, let porMes {
            estado = prazo < hoje || porMes > poupancaPorObjetivo ? .atrasado : .noRitmo
        } else {
            estado = .semPrazo
        }
    }

    /// "Faltam 2 150 € · 179 €/mês até dez. 2027".
    var frase: String {
        guard falta > .zero else { return String(localized: "Objetivo cumprido") }
        let faltam = String(localized: "Faltam \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoInteiroAgrupado(AjusteDaDivisao.arredondarParaCima(falta))))")
        guard let porMes, let prazo else { return String(localized: "\(faltam) · sem prazo") }
        return String(localized: "\(faltam) · \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoInteiroAgrupado(porMes)))/mês até \(Self.mesCurto(prazo))")
    }

    /// "dez. 2027".
    static func mesCurto(_ data: Date) -> String {
        let mes = data.formatted(.dateTime.month(.abbreviated).locale(FormatadorDeMoeda.localidade))
        let ano = Calendar.current.component(.year, from: data)
        return "\(mes) \(ano)"
    }
}

/// O selo do estado: neutro quando corre bem, âmbar quando está atrasado.
private struct SeloDeRitmo: View {
    let estado: RitmoDoObjetivo.Estado

    var body: some View {
        let (texto, fundo): (Color, Color) = estado == .atrasado
            ? (Tema.aviso, Tema.fundoDoAviso)
            : (Tema.tintaSuave, Tema.bege)
        Text(estado.titulo)
            .font(Tema.fonte(11, .semibold))
            .foregroundStyle(texto)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(fundo, in: Capsule())
    }
}

/// O cartão de objetivo: ícone 3D, nome e estado; o valor com cêntimos
/// pequenos, a barra, o prazo e o ritmo; e "+ Reforçar".
private struct CartaoDeObjetivo: View {
    let meta: Meta
    let ritmo: RitmoDoObjetivo
    let aoAbrir: () -> Void
    let aoReforcar: () -> Void

    private var fracao: Double {
        guard meta.valorAlvo > .zero else { return 0 }
        return (meta.valorPoupado as NSDecimalNumber).doubleValue / (meta.valorAlvo as NSDecimalNumber).doubleValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Tocar no cartão abre o detalhe.
            Button(action: aoAbrir) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        IconeDourado(simbolo: meta.simbolo, lado: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(meta.nome)
                                .font(Tema.fonte(16, .semibold))
                                .foregroundStyle(Tema.tinta)
                            if let descricao = meta.descricao, !descricao.isEmpty {
                                Text(descricao)
                                    .font(Tema.fonte(12))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 8)
                        // "Sem prazo" já se lê na frase do ritmo.
                        if ritmo.estado != .semPrazo {
                            SeloDeRitmo(estado: ritmo.estado)
                        }
                    }

                    HStack(alignment: .firstTextBaseline) {
                        ValorEmEuros(valor: meta.valorPoupado, tamanho: 24, peso: .medium)
                            .numeroAnimado(meta.valorPoupado)
                        Spacer()
                        Text("de \(FormatadorDeMoeda.texto(meta.valorAlvo))")
                            .font(Tema.fonte(12))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                    }

                    BarraDeProgresso(fracao: fracao)

                    Text(ritmo.frase)
                        .font(Tema.fonte(12))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Abre o detalhe do objetivo")

            HStack {
                Text("\(Int((fracao * 100).rounded()))% concluído")
                    .font(Tema.fonte(11))
                    .foregroundStyle(Tema.tintaSuave)
                Spacer()
                // Botão pequeno, com o "+" à esquerda.
                BotaoPequeno(titulo: "Reforçar", simbolo: "plus", acao: aoReforcar)
                    .accessibilityLabel("Reforçar \(meta.nome)")
            }
        }
        // A mesma margem em toda a volta: o "Reforçar" não fica encostado
        // ao canto curvo do cartão.
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }
}

/// O detalhe de um objetivo: o progresso, o prazo, o ritmo e as ações.
private struct DetalheDoObjetivo: View {
    @Environment(\.dismiss) private var dismiss

    let meta: Meta
    let poupancaPorObjetivo: Decimal

    @Query(sort: \ReforcoDaMeta.data, order: .reverse) private var todosOsReforcos: [ReforcoDaMeta]

    @State private var aReforcar = false
    @State private var aEditar = false

    /// Só os reforços deste objetivo — filtrado aqui porque o predicado do
    /// `@Query` não consegue capturar a instância de `meta`.
    private var reforcos: [ReforcoDaMeta] {
        todosOsReforcos.filter { $0.meta?.persistentModelID == meta.persistentModelID }
    }

    private var ritmo: RitmoDoObjetivo {
        RitmoDoObjetivo(meta: meta, poupancaPorObjetivo: poupancaPorObjetivo)
    }

    private var fracao: Double {
        guard meta.valorAlvo > .zero else { return 0 }
        return (meta.valorPoupado as NSDecimalNumber).doubleValue / (meta.valorAlvo as NSDecimalNumber).doubleValue
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CabecalhoDeEcra(legenda: "Objetivo", titulo: meta.nome, aoVoltar: { dismiss() }, simboloDeVoltar: "xmark") {
                    BotaoDeExplicacao(titulo: "O ritmo do objetivo", pontos: [
                        PontoDeExplicacao("checkmark.circle", "No ritmo", "A poupança planeada para este mês chega para o ritmo que o prazo pede."),
                        PontoDeExplicacao("exclamationmark.circle", "Atrasado", "A poupança planeada não chega para o prazo. Reforça, aumenta a poupança do mês ou adia a data."),
                        PontoDeExplicacao("calendar", "Sem prazo", "Define uma data para a Lume calcular quanto precisas de guardar por mês."),
                        PontoDeExplicacao("flag.checkered", "Concluído", "Chegaste ao valor. Podes manter o objetivo ou criar um novo."),
                    ])
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Legenda("Já guardaste")
                            ValorEmEuros(valor: meta.valorPoupado, tamanho: 34, peso: .medium)
                                .numeroAnimado(meta.valorPoupado)
                            Text("de \(FormatadorDeMoeda.texto(meta.valorAlvo))")
                                .font(Tema.fonte(13))
                                .monospacedDigit()
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        Spacer()
                        IconeDourado(simbolo: meta.simbolo, lado: 56)
                    }
                    BarraDeProgresso(fracao: fracao)
                    HStack {
                        Text("\(Int((fracao * 100).rounded()))% concluído")
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                        Spacer()
                        SeloDeRitmo(estado: ritmo.estado)
                    }
                }
                .padding(20)
                .cartao()

                VStack(spacing: 0) {
                    linha(String(localized: "Falta"), FormatadorDeMoeda.texto(ritmo.falta))
                    Divider().overlay(Tema.separador)
                    linha(String(localized: "Prazo"), meta.dataLimite.map {
                        $0.formatted(.dateTime.day().month(.wide).year().locale(FormatadorDeMoeda.localidade))
                    } ?? String(localized: "Sem prazo"))
                    if let porMes = ritmo.porMes, let meses = ritmo.meses {
                        Divider().overlay(Tema.separador)
                        linha(String(localized: "Por mês"), meses == 1
                              ? String(localized: "\(FormatadorDeMoeda.texto(porMes)) · 1 mês")
                              : String(localized: "\(FormatadorDeMoeda.texto(porMes)) · \(meses) meses"))
                        Divider().overlay(Tema.separador)
                        linha(String(localized: "Poupança do mês para este objetivo"), FormatadorDeMoeda.texto(poupancaPorObjetivo.arredondadoACentimos()))
                    }
                }
                .padding(.horizontal, 16)
                .cartao()

                if !reforcos.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Legenda("Histórico de reforços")
                            .padding(.top, 14)
                        ForEach(reforcos) { reforco in
                            HStack(alignment: .firstTextBaseline) {
                                Text(reforco.data.formatted(
                                    .dateTime.day().month(.wide).locale(FormatadorDeMoeda.localidade)
                                ))
                                .font(Tema.fonte(14))
                                .foregroundStyle(Tema.tintaSuave)
                                Spacer(minLength: 12)
                                Text("+\(FormatadorDeMoeda.texto(reforco.valor))")
                                    .font(Tema.fonte(14, .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Tema.positivo)
                            }
                            .padding(.vertical, 10)
                            .accessibilityElement(children: .combine)
                            if reforco.persistentModelID != reforcos.last?.persistentModelID {
                                Divider().overlay(Tema.separador)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .cartao()
                }

                if let descricao = meta.descricao, !descricao.isEmpty {
                    Text(descricao)
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                }

                // A explicação de cada selo vive no "ⓘ"; à vista fica só
                // o que fazer quando o objetivo está atrasado.
                if ritmo.estado == .atrasado {
                    Text("Reforça, poupa mais este mês ou adia a data.")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 10) {
                    BotaoLume(titulo: "Reforçar objetivo", simbolo: "plus") { aReforcar = true }
                    BotaoLume(titulo: "Editar objetivo", simbolo: "pencil", estilo: .secundario) { aEditar = true }
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $aReforcar) {
            ReforcoDeObjetivo(meta: meta)
        }
        .sheet(isPresented: $aEditar) {
            // Se o objetivo for eliminado, o detalhe fecha também.
            FormularioDeObjetivo(meta: meta, aoEliminar: { dismiss() })
        }
    }

    private func linha(_ rotulo: String, _ valor: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(rotulo)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tintaSuave)
            Spacer(minLength: 12)
            Text(valor)
                .font(Tema.fonte(14, .medium))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

/// Linha de limite na lista agrupada. Uma leitura por linha, sem sinais a
/// competir: em cima o nome e o que se gastou ("148,58 € de 160 €"), a
/// barra com a cor do estado e, por baixo, o que sobra (ou "Passaste X €",
/// o único texto a vermelho) e a percentagem discreta à direita.
private struct LinhaDeOrcamento: View {
    let categoria: Categoria
    let gasto: Decimal

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconeDeCategoria(categoria: categoria, lado: 38)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(categoria.nome.traduzido)
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    // O formato partilhado com o Resumo: o gasto em destaque, o limite em cinzento.
                    Text(FormatadorDeMoeda.texto(gasto))
                        .font(Tema.fonte(14, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .numeroAnimado(gasto)
                    Text("de \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoInteiroAgrupado(orcamento)))")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                BarraDeProgresso(fracao: fracao, comEstado: true)
                HStack {
                    Text(legendaDisponivel)
                        .fontWeight(ultrapassado ? .semibold : .regular)
                        .foregroundStyle(ultrapassado ? Tema.negativo : Tema.tintaSuave)
                    Spacer()
                    Text("\(Int((fracao * 100).rounded()))%")
                        .foregroundStyle(Tema.tintaSuave)
                }
                .font(Tema.fonte(12))
                .monospacedDigit()
            }
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(categoria.nome.traduzido): \(FormatadorDeMoeda.texto(gasto)) de \(FormatadorDeMoeda.texto(orcamento)). \(legendaDisponivel)")
    }

    private var orcamento: Decimal { categoria.limite(em: .now) ?? .zero }

    private var ultrapassado: Bool { orcamento > .zero && gasto > orcamento }

    private var fracao: Double {
        guard orcamento > .zero else { return 0 }
        return (gasto as NSDecimalNumber).doubleValue / (orcamento as NSDecimalNumber).doubleValue
    }

    private var legendaDisponivel: String {
        let restante = orcamento - gasto
        guard restante >= .zero else {
            return String(localized: "Passaste \(FormatadorDeMoeda.texto(-restante))")
        }
        return String(localized: "\(FormatadorDeMoeda.texto(restante)) disponíveis")
    }
}

/// O detalhe de um limite: o mesmo resumo da linha, maior, e os movimentos
/// do mês nesta categoria — para perceber de onde vem o número, não só vê-lo.
private struct DetalheDoLimiteView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    let categoria: Categoria
    let transacoes: [Transacao]

    @State private var aEditar = false

    private var movimentosDoMes: [Transacao] {
        let calendario = Calendar.current
        return transacoes
            .filter {
                $0.tipo == .despesa
                    && $0.categoria?.persistentModelID == categoria.persistentModelID
                    && calendario.isDate($0.data, equalTo: .now, toGranularity: .month)
            }
            .sorted { $0.data > $1.data }
    }

    private var gasto: Decimal { movimentosDoMes.reduce(.zero) { $0 + $1.valor } }
    private var orcamento: Decimal { categoria.limite(em: .now) ?? .zero }

    private var fracao: Double {
        guard orcamento > .zero else { return 0 }
        return (gasto as NSDecimalNumber).doubleValue / (orcamento as NSDecimalNumber).doubleValue
    }

    private var legendaDisponivel: String {
        let restante = orcamento - gasto
        guard restante >= .zero else { return String(localized: "Passaste \(FormatadorDeMoeda.texto(-restante))") }
        return String(localized: "\(FormatadorDeMoeda.texto(restante)) disponíveis")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CabecalhoDeEcra(legenda: "Limite por categoria", titulo: categoria.nome, aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        IconeDeCategoria(categoria: categoria, lado: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            ValorEmEuros(valor: gasto, tamanho: 26)
                            Text("de \(FormatadorDeMoeda.texto(orcamento)) este mês")
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        Spacer()
                        CapsulaDePercentagem(fracao: fracao)
                    }
                    BarraDeProgresso(fracao: fracao, comEstado: true)
                    HStack {
                        Text(legendaDisponivel)
                            .font(Tema.fonte(13, .medium))
                            .foregroundStyle(orcamento > .zero && gasto > orcamento ? Tema.negativo : Tema.tintaSuave)
                        Spacer()
                        BotaoPequeno(titulo: "Editar limite", simbolo: "slider.horizontal.3") { aEditar = true }
                    }
                }
                .padding(20)
                .cartao()

                if movimentosDoMes.isEmpty {
                    EstadoVazio(
                        ilustracao: .lupa,
                        titulo: String(localized: "Sem movimentos"),
                        texto: String(localized: "Ainda não há despesas em \(categoria.nome.traduzido) este mês.")
                    )
                } else {
                    TituloDeSeccao(titulo: "Movimentos do mês")
                    VStack(spacing: 0) {
                        ForEach(movimentosDoMes) { transacao in
                            LinhaDeTransacao(transacao: transacao, estilo: .extrato)
                            if transacao.persistentModelID != movimentosDoMes.last?.persistentModelID {
                                Divider().overlay(Tema.separador)
                                    .padding(.leading, 50)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .cartao()
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $aEditar) {
            EditarLimitesView(categorias: categorias)
        }
    }
}

/// O ecrã 12: orçamento mensal em destaque e um campo por categoria.
private struct EditarLimitesView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Query private var definicoes: [DefinicoesDoMes]

    let categorias: [Categoria]

    /// 0 = mês atual; recuar 1 para corrigir, avançar até 6 para planear.
    @State private var deslocacaoDeMes = 0
    @State private var guardou = 0

    private var dataSelecionada: Date {
        Calendar.current.date(byAdding: .month, value: deslocacaoDeMes, to: .now) ?? .now
    }

    private var definicoesDoMes: DefinicoesDoMes? {
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: dataSelecionada)
        let mes = calendario.component(.month, from: dataSelecionada)
        return definicoes.first { $0.ano == ano && $0.mes == mes }
    }

    /// Sem `@Attribute(.unique)` (CloudKit), a unicidade é garantida aqui:
    /// procurar antes de inserir.
    private func garantirDefinicoes() {
        guard definicoesDoMes == nil else { return }
        let calendario = Calendar.current
        contexto.insert(DefinicoesDoMes(
            ano: calendario.component(.year, from: dataSelecionada),
            mes: calendario.component(.month, from: dataSelecionada)
        ))
        try? contexto.save()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(
                    legenda: dataSelecionada.formatted(.dateTime.month(.wide).year().locale(FormatadorDeMoeda.localidade)),
                    titulo: "Editar limites",
                    aoVoltar: { dismiss() },
                    simboloDeVoltar: "xmark"
                )

                // Setas para corrigir o mês anterior ou planear os próximos:
                // os mesmos botões redondos do resto da app, com alvo a sério.
                HStack {
                    BotaoRedondo(simbolo: "chevron.left", rotulo: "Mês anterior") { mudarDeMes(-1) }
                        .disabled(deslocacaoDeMes <= -1)
                        .opacity(deslocacaoDeMes <= -1 ? 0.35 : 1)
                    Spacer()
                    Text(deslocacaoDeMes == 0 ? String(localized: "Este mês") : dataSelecionada.formatted(.dateTime.month(.wide).locale(FormatadorDeMoeda.localidade)).capitalized)
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .contentTransition(.opacity)
                    Spacer()
                    BotaoRedondo(simbolo: "chevron.right", rotulo: "Mês seguinte") { mudarDeMes(1) }
                        .disabled(deslocacaoDeMes >= 6)
                        .opacity(deslocacaoDeMes >= 6 ? 0.35 : 1)
                }
                .sensoryFeedback(.selection, trigger: deslocacaoDeMes)

                if let selecionadas = definicoesDoMes {
                    cartaoDoOrcamento(selecionadas)
                }

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(categorias) { categoria in
                        linhaDeCategoria(categoria)
                        if categoria.persistentModelID != categorias.last?.persistentModelID {
                            Divider().overlay(Tema.separador)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .cartao()

                BotaoLume(titulo: "Guardar limites", simbolo: "checkmark") {
                    try? contexto.save()
                    guardou += 1
                    dismiss()
                }

                Text("Os movimentos existentes mantêm-se no teu histórico.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .scrollDismissesKeyboard(.interactively)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: guardou)
        .onAppear { garantirDefinicoes() }
        .onChange(of: deslocacaoDeMes) { garantirDefinicoes() }
        // Os campos escrevem logo nos dados: fechar com o × ou a deslizar
        // também guarda, para nunca ficar meio gravado.
        .onDisappear { try? contexto.save() }
    }

    private func mudarDeMes(_ delta: Int) {
        withAnimation(Tema.Movimento.rapido) { deslocacaoDeMes += delta }
    }

    /// A soma dos limites com a poupança, para comparar com o orçamento.
    private func somaDistribuida(_ selecionadas: DefinicoesDoMes) -> Decimal {
        categorias.reduce(Decimal.zero) { $0 + ($1.orcamentoMensal ?? .zero) } + selecionadas.poupancaPlaneada
    }

    private func cartaoDoOrcamento(_ selecionadas: DefinicoesDoMes) -> some View {
        @Bindable var selecionadas = selecionadas
        return VStack(alignment: .leading, spacing: 8) {
            Legenda("Orçamento mensal")
            TextField(value: $selecionadas.rendimentoEsperado, format: .euros, prompt: Text(verbatim: FormatadorDeMoeda.texto(0)).foregroundStyle(Tema.placeholder)) {
                Text("Orçamento mensal")
            }
            .keyboardType(.decimalPad)
            .font(Tema.fonte(31, .medium))
            .monospacedDigit()
            .foregroundStyle(Tema.tinta)
            HStack {
                Text("Poupança planeada")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                Spacer()
                CampoDeEuros(valor: $selecionadas.poupancaPlaneada, tamanho: 14)
            }
            // A conta à vista enquanto se escreve: quanto falta distribuir
            // pelas categorias, ou quanto se passou do orçamento.
            let falta = selecionadas.rendimentoEsperado - somaDistribuida(selecionadas)
            Group {
                if selecionadas.rendimentoEsperado <= .zero {
                    Text("Escreve o orçamento e distribui-o pelas categorias.")
                        .foregroundStyle(Tema.tintaSuave)
                } else if falta > .zero {
                    Text("Faltam \(FormatadorDeMoeda.texto(falta)) por distribuir pelas categorias.")
                        .foregroundStyle(Tema.tintaSuave)
                } else if falta < .zero {
                    Text("Os limites passam o orçamento em \(FormatadorDeMoeda.texto(-falta)).")
                        .foregroundStyle(Tema.negativo)
                } else {
                    Label("Orçamento todo distribuído", systemImage: "checkmark")
                        .foregroundStyle(Tema.ouro)
                }
            }
            .font(Tema.fonte(12, .medium))
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(Tema.Movimento.suave, value: falta)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .cartaoCafe()
    }

    private func linhaDeCategoria(_ categoria: Categoria) -> some View {
        @Bindable var categoria = categoria
        return HStack(spacing: 12) {
            IconeDeCategoria(categoria: categoria, lado: 32)
            Text(categoria.nome.traduzido)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
            Spacer()
            CampoDeEuros(
                valor: Binding(
                    get: { categoria.orcamentoMensal ?? .zero },
                    set: { categoria.orcamentoMensal = $0 > .zero ? $0 : nil }
                )
            )
            .accessibilityLabel("Limite de \(categoria.nome.traduzido)")
        }
        .frame(minHeight: 52)
    }
}

/// O ecrã 10: criar (ou editar) um objetivo de poupança.
private struct FormularioDeObjetivo: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    let meta: Meta?
    /// Para quem abriu o formulário (o detalhe) fechar também.
    var aoEliminar: (() -> Void)?

    @State private var nome: String
    @State private var descricao: String
    @State private var valorAlvo: Decimal
    @State private var valorInicial: Decimal
    @State private var temPrazo: Bool
    @State private var prazo: Date
    @State private var simbolo: String
    @State private var confirmarEliminar = false
    @State private var guardou = 0
    @FocusState private var campoFocado: Campo?
    @Namespace private var espacoDoIcone

    private enum Campo { case nome, descricao, valor, inicial }

    private static let simbolos = [
        "target", "airplane", "house.fill", "car.fill", "gift.fill",
        "graduationcap.fill", "heart.fill", "banknote.fill",
    ]

    /// Para o VoiceOver: o nome de cada ícone, não o do símbolo.
    private static func nomeDoIcone(_ simbolo: String) -> String {
        switch simbolo {
        case "airplane": String(localized: "Viagem")
        case "house.fill": String(localized: "Casa")
        case "car.fill": String(localized: "Carro")
        case "gift.fill": String(localized: "Presente")
        case "graduationcap.fill": String(localized: "Estudos")
        case "heart.fill": String(localized: "Saúde")
        case "banknote.fill": String(localized: "Dinheiro")
        default: String(localized: "Objetivo")
        }
    }

    private var nomeValido: Bool { !nome.trimmingCharacters(in: .whitespaces).isEmpty }
    private var podeGuardar: Bool { nomeValido && valorAlvo > .zero }

    /// O que falta para o botão ficar ativo, dito em concreto.
    private var oQueFalta: String? {
        switch (nomeValido, valorAlvo > .zero) {
        case (false, false): String(localized: "Dá um nome e um valor ao objetivo.")
        case (false, true): String(localized: "Falta o nome do objetivo.")
        case (true, false): String(localized: "Falta o valor que queres juntar.")
        case (true, true): nil
        }
    }

    init(meta: Meta?, aoEliminar: (() -> Void)? = nil) {
        self.meta = meta
        self.aoEliminar = aoEliminar
        self.nome = meta?.nome ?? ""
        self.descricao = meta?.descricao ?? ""
        self.valorAlvo = meta?.valorAlvo ?? .zero
        self.valorInicial = meta?.valorPoupado ?? .zero
        self.temPrazo = meta?.dataLimite != nil
        self.prazo = meta?.dataLimite
            ?? Calendar.current.date(byAdding: .month, value: 3, to: .now) ?? .now
        self.simbolo = meta?.simbolo ?? "target"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(
                    legenda: "Objetivos",
                    titulo: meta == nil ? "Um novo objetivo" : "Editar objetivo",
                    aoVoltar: { dismiss() },
                    simboloDeVoltar: "xmark"
                )

                if meta == nil {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            IconeDourado(simbolo: simbolo, lado: 34)
                            Text("O próximo passo começa aqui.")
                                .font(Tema.fonte(17, .semibold))
                                .foregroundStyle(Tema.tinta)
                        }
                        Text("Define um valor e uma data.")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .cartaoCafe()
                }

                // Os campos vivem num cartão branco, como no frame.
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Legenda("Ícone")
                        // Oito ícones a toda a largura, cada um com 44 pt de alvo;
                        // o círculo da escolha desliza de um para o outro.
                        HStack(spacing: 2) {
                            ForEach(Self.simbolos, id: \.self) { nome in
                                let escolhido = nome == simbolo
                                Button {
                                    withAnimation(Tema.Movimento.rapido) { simbolo = nome }
                                } label: {
                                    IconeDourado(simbolo: nome, lado: 26)
                                        .padding(4)
                                        .background {
                                            if escolhido {
                                                Circle().fill(Tema.areia)
                                                    .matchedGeometryEffect(id: "icone", in: espacoDoIcone)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(EscalaAoTocar())
                                .accessibilityLabel(Self.nomeDoIcone(nome))
                                .accessibilityAddTraits(escolhido ? .isSelected : [])
                            }
                        }
                        .sensoryFeedback(.selection, trigger: simbolo)
                    }
                    campo("Nome do objetivo") {
                        TextField(text: $nome, prompt: Text("Ex.: próxima viagem").foregroundStyle(Tema.placeholder)) {
                            Text("Nome do objetivo")
                        }
                        .focused($campoFocado, equals: .nome)
                        .submitLabel(.next)
                        .onSubmit { campoFocado = .descricao }
                    }
                    campo("Para que serve? (opcional)") {
                        TextField(text: $descricao, prompt: Text("Ex.: um plano para dezembro").foregroundStyle(Tema.placeholder)) {
                            Text("Para que serve")
                        }
                        .focused($campoFocado, equals: .descricao)
                        .submitLabel(.next)
                        .onSubmit { campoFocado = .valor }
                    }
                    campo("Quanto queres juntar?") {
                        TextField(value: $valorAlvo, format: .euros, prompt: Text(verbatim: FormatadorDeMoeda.texto(0)).foregroundStyle(Tema.placeholder)) {
                            Text("Valor do objetivo")
                        }
                        .keyboardType(.decimalPad)
                        .monospacedDigit()
                        .focused($campoFocado, equals: .valor)
                    }
                    // O interruptor à direita, em tamanho normal; a data
                    // aparece à esquerda quando há prazo.
                    campo("Até quando?") {
                        HStack {
                            if temPrazo {
                                DatePicker("Prazo", selection: $prazo, displayedComponents: .date)
                                    .labelsHidden()
                                    .environment(\.locale, FormatadorDeMoeda.localidade)
                                    .transition(.opacity)
                            } else {
                                Text("Sem data definida")
                                    .font(Tema.fonte(16, .medium))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .transition(.opacity)
                            }
                            Spacer(minLength: 8)
                            Toggle("Com prazo", isOn: $temPrazo.animation(Tema.Movimento.rapido))
                                .labelsHidden()
                                .tint(Tema.dourado)
                                .padding(.trailing, 6)
                        }
                    }
                    campo("Já tens guardado") {
                        TextField(value: $valorInicial, format: .euros, prompt: Text(verbatim: FormatadorDeMoeda.texto(0)).foregroundStyle(Tema.placeholder)) {
                            Text("Valor já guardado")
                        }
                        .keyboardType(.decimalPad)
                        .monospacedDigit()
                        .focused($campoFocado, equals: .inicial)
                    }
                }
                .padding(20)
                .cartao()

                VStack(alignment: .leading, spacing: 8) {
                    BotaoLume(
                        titulo: meta == nil ? "Criar objetivo" : "Guardar alterações",
                        simbolo: meta == nil ? "plus" : "checkmark"
                    ) {
                        guardar()
                    }
                    .disabled(!podeGuardar)

                    // Enquanto o botão está cinzento, diz-se porquê.
                    Text(oQueFalta ?? String(localized: "Podes alterar o valor ou a data a qualquer momento."))
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                        .contentTransition(.opacity)
                        .animation(Tema.Movimento.rapido, value: oQueFalta)
                }

                if meta != nil {
                    BotaoLume(titulo: "Eliminar objetivo", simbolo: "trash", estilo: .destrutivo) {
                        confirmarEliminar = true
                    }
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .scrollDismissesKeyboard(.interactively)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: guardou)
        .toolbar {
            // O teclado numérico não tem "Enter": um OK para o fechar.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") { campoFocado = nil }
                    .font(Tema.fonte(15, .semibold))
            }
        }
        .confirmationDialog(
            "Eliminar este objetivo?",
            isPresented: $confirmarEliminar,
            titleVisibility: .visible
        ) {
            Button("Eliminar", role: .destructive) { eliminar() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("\(meta?.nome ?? "") · \(FormatadorDeMoeda.texto(meta?.valorPoupado ?? .zero)) guardados. Não é possível desfazer.")
        }
    }

    private func eliminar() {
        guard let meta else { return }
        SomDoSistema.aviso.tocar()
        contexto.delete(meta)
        try? contexto.save()
        dismiss()
        aoEliminar?()
    }

    /// Campo do frame: legenda pequena e caixa de 43 pt (raio 12)
    /// com o texto 16 Medium.
    private func campo(_ legenda: String, @ViewBuilder conteudo: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Legenda(legenda)
            HStack {
                conteudo()
                    .font(Tema.fonte(16, .medium))
                    .foregroundStyle(Tema.tinta)
                Spacer(minLength: 0)
            }
            .padding(.leading, 12)
            .frame(minHeight: 44)
            .background(Tema.fundo, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Tema.separador, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private func guardar() {
        let nome = nome.trimmingCharacters(in: .whitespaces)
        let descricao = descricao.trimmingCharacters(in: .whitespaces)
        if let meta {
            meta.nome = nome
            meta.descricao = descricao.isEmpty ? nil : descricao
            meta.valorAlvo = valorAlvo
            meta.valorPoupado = valorInicial
            meta.dataLimite = temPrazo ? prazo : nil
            meta.simbolo = simbolo
        } else {
            contexto.insert(Meta(
                nome: nome,
                descricao: descricao.isEmpty ? nil : descricao,
                valorAlvo: valorAlvo,
                valorPoupado: valorInicial,
                dataLimite: temPrazo ? prazo : nil,
                simbolo: simbolo
            ))
        }
        try? contexto.save()
        guardou += 1
        dismiss()
    }
}

/// Folha pequena para reforçar um objetivo com um valor.
private struct ReforcoDeObjetivo: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    let meta: Meta

    @State private var valor: Decimal?
    @State private var guardou = 0
    @FocusState private var focado: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                IconeDourado(simbolo: meta.simbolo, lado: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Legenda("Reforçar objetivo")
                    Text(meta.nome)
                        .font(Tema.fonte(17, .semibold))
                        .foregroundStyle(Tema.tinta)
                }
            }

            TextField(value: $valor, format: .euros, prompt: Text(verbatim: FormatadorDeMoeda.texto(0)).foregroundStyle(Tema.placeholder)) {
                Text("Valor a adicionar")
            }
            .keyboardType(.decimalPad)
            .font(Tema.fonte(34, .semibold))
            .monospacedDigit()
            .foregroundStyle(Tema.tinta)
            .focused($focado)

            // Antes de confirmar, o resultado: com quanto fica o objetivo.
            Text("Ficas com \(FormatadorDeMoeda.texto(meta.valorPoupado + (valor ?? .zero))) de \(FormatadorDeMoeda.texto(meta.valorAlvo)).")
                .font(Tema.fonte(13))
                .monospacedDigit()
                .foregroundStyle(Tema.tintaSuave)
                .contentTransition(.numericText())
                .animation(Tema.Movimento.suave, value: valor)

            BotaoLume(titulo: "Adicionar ao objetivo", simbolo: "plus") {
                let valor = valor ?? .zero
                meta.valorPoupado += valor
                contexto.insert(ReforcoDaMeta(valor: valor, meta: meta))
                try? contexto.save()
                guardou += 1
                dismiss()
            }
            .disabled((valor ?? .zero) <= .zero)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Tema.margemDoEcra)
        .padding(.top, Tema.topoDaFolha + 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.fundo)
        .presentationDetents([.height(330)])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: guardou)
        // O valor é a única coisa a escrever: o teclado abre logo.
        .onAppear { focado = true }
    }
}

#Preview("Orçamentos") {
    OrcamentoView()
        .modelContainer(ContentorDeDados.emMemoria())
}

#Preview("Objetivos") {
    OrcamentoView(mostrarObjetivos: true)
        .modelContainer(ContentorDeDados.emMemoria())
}

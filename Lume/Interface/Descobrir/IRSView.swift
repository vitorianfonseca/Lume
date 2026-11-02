import SwiftData
import SwiftUI

/// O IRS do ano: as deduções que já levas (a partir dos movimentos das
/// categorias ligadas ao IRS), os prazos e os guias.
struct IRSView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(EstadoDoDescobrir.self) private var estado
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var transacoes: [Transacao]

    private var ano: Int { Calendar.current.component(.year, from: .now) }

    private var linhas: [LinhaDeDeducao] {
        let despesas = transacoes.compactMap { transacao -> DespesaParaIRS? in
            guard transacao.tipo == .despesa, let tipo = transacao.categoria?.deducao else { return nil }
            return DespesaParaIRS(tipo: tipo, valor: abs(transacao.valor), data: transacao.data)
        }
        return DeducoesDoIRS.calcular(despesas, ano: ano, parametros: estado.pacote?.parametros ?? [:], calendario: .current, idade: estado.idade())
    }

    /// Categorias por ligar que têm uma sugestão óbvia pelo nome.
    private var sugestoes: [(Categoria, TipoDeDeducao)] {
        categorias.compactMap { categoria in
            guard categoria.deducao == nil, let tipo = DeducoesDoIRS.sugestao(paraCategoria: categoria.nome) else { return nil }
            return (categoria, tipo)
        }
    }

    private var prazos: [PrazoMarcado] { estado.prazos.filter { $0.prazo.tema == .irs } }
    private var guias: [Guia] {
        guard let pacote = estado.pacote else { return [] }
        return pacote.visiveis(pacote.guias).filter { $0.tema == .irs }
    }

    /// Conta as ligações feitas, para confirmar cada uma com um toque.
    @State private var ligacoes = 0

    var body: some View {
        EcraDoDescobrir(titulo: String(localized: "IRS"), tema: .irs, explicacao: BotaoDeExplicacao(titulo: "IRS", pontos: [
            PontoDeExplicacao("link", "Ligar categorias", "Liga categorias ao IRS e a Lume conta as despesas delas nas deduções. Podes mudar em Perfil → Categorias."),
            PontoDeExplicacao("chart.bar", "O teto de cada dedução", "A barra mostra quanto já usaste do teto e quanto falta em despesas."),
        ])) {
            // Quem ainda não entrega IRS não vê contas de deduções que não são suas.
            situacaoNoIRS.entrada(0)
            if estado.respostas["irs"] != .texto("nenhum") {
                esteAno.entrada(0)
                ligarCategorias.entrada(1)
            }
            prazosDoIRS.entrada(2)
            escolhasQuePoupam.entrada(3)
            if !linhas.isEmpty {
                NotaDeRodape("Estimativa a partir dos teus movimentos. O valor certo está no e-Fatura e no Portal das Finanças.")
            }
        }
        .sensoryFeedback(.success, trigger: ligacoes)
        .onAppear(perform: prepararParaCapturas)
    }

    // MARK: - Sem IRS próprio

    /// Pelas respostas do Descobrir: dependente no IRS dos pais, ou sem IRS.
    @ViewBuilder
    private var situacaoNoIRS: some View {
        switch estado.respostas["irs"] {
        case .texto("dependente"):
            CartaoDeSeccao(titulo: String(localized: "Entras no IRS dos teus pais"), simbolo: "person.2") {
                Text("As tuas despesas de saúde e educação contam para o IRS deles. Pede sempre fatura com o teu NIF — é dinheiro que volta para casa.")
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
            }
        case .texto("nenhum"):
            CartaoDeSeccao(titulo: String(localized: "Ainda não tens IRS para entregar"), simbolo: "hourglass") {
                Text("Quando começares a trabalhar, a Lume ajuda-te com a primeira declaração. Até lá, não há nada a fazer aqui.")
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Este ano

    private var esteAno: some View {
        VStack(alignment: .leading, spacing: 18) {
            if linhas.isEmpty {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 8) {
                        Legenda(String(localized: "Este ano · \(String(ano))"))
                        Text("Quanto já deduzes")
                            .font(Tema.fonte(22, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .padding(.top, 4)
                        Text("Liga categorias e a Lume conta as deduções.")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Ilustracao(tipo: .graficos, escala: 0.56)
                        .padding(.trailing, -12)
                }
            } else {
                let total = linhas.reduce(Decimal.zero) { $0 + $1.deducao }
                VStack(alignment: .leading, spacing: 6) {
                    Legenda(String(localized: "Este ano · \(String(ano))"))
                    Text("Já deduzes até")
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tintaSuave)
                        .padding(.top, 6)
                    ValorEmEuros(valor: total, tamanho: 40, emEuros: true)
                        .animation(Tema.Movimento.suave, value: total)
                }
                VStack(spacing: 0) {
                    ForEach(Array(linhas.enumerated()), id: \.element.id) { indice, linha in
                        if indice > 0 { Divisoria(recuo: 50).padding(.vertical, 12) }
                        linhaDeDeducao(linha)
                    }
                }
                .padding(16)
                .background(Tema.superficie.opacity(0.75), in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    private func linhaDeDeducao(_ linha: LinhaDeDeducao) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconeDourado(simbolo: linha.tipo.simbolo, lado: 38)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(linha.tipo.titulo)
                        .font(Tema.fonte(14, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Spacer()
                    Text(FormatadorDeMoeda.emEuros(linha.deducao))
                        .font(Tema.fonte(15, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                }
                if let teto = linha.teto, teto > 0 {
                    BarraDeProgresso(fracao: (linha.deducao / teto as NSDecimalNumber).doubleValue)
                    Text((linha.faltaParaOTeto ?? 0) > 0
                         ? String(localized: "Faltam \(FormatadorDeMoeda.emEuros(linha.faltaParaOTeto ?? 0)) em despesas para o teto de \(FormatadorDeMoeda.emEuros(teto))")
                         : String(localized: "Teto de \(FormatadorDeMoeda.emEuros(teto)) atingido"))
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Ligar categorias

    @ViewBuilder
    private var ligarCategorias: some View {
        if !sugestoes.isEmpty {
            // Sem frase de apoio: o cartão de cima já diz para que serve.
            CartaoDeSeccao(titulo: "Ligar categorias ao IRS", simbolo: "link") {
                VStack(spacing: 0) {
                    ForEach(Array(sugestoes.enumerated()), id: \.element.0.id) { indice, par in
                        let (categoria, tipo) = par
                        if indice > 0 { Divisoria(recuo: 52).padding(.vertical, 10) }
                        HStack(spacing: 12) {
                            IconeDeCategoria(categoria: categoria, lado: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(categoria.nome.traduzido)
                                    .font(Tema.fonte(15, .medium))
                                    .foregroundStyle(Tema.tinta)
                                Text("conta como \(tipo.titulo)")
                                    .font(Tema.fonte(12))
                                    .foregroundStyle(Tema.tintaSuave)
                            }
                            Spacer(minLength: 8)
                            Button {
                                withAnimation(Tema.Movimento.mola) {
                                    categoria.deducao = tipo
                                    try? contexto.save()
                                }
                                ligacoes += 1
                            } label: {
                                // A cápsula fica com 32 pt, mas o toque apanha 44.
                                Text("Ligar")
                                    .font(Tema.fonte(13, .semibold))
                                    .foregroundStyle(Tema.castanho)
                                    .padding(.horizontal, 14)
                                    .frame(height: 32)
                                    .background(Tema.cafe, in: Capsule())
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(ToqueDeCartao())
                            .accessibilityLabel(String(localized: "Ligar \(categoria.nome.traduzido) ao IRS"))
                        }
                        .transition(.cartao)
                    }
                }
            }
        }
    }

    // MARK: - Prazos e guias

    @ViewBuilder
    private var prazosDoIRS: some View {
        if !prazos.isEmpty {
            SeccaoDoDescobrir(titulo: "Prazos") {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(prazos.enumerated()), id: \.element.id) { indice, marcado in
                        if indice > 0 { Divisoria(recuo: 54).padding(.vertical, 12) }
                        HStack(alignment: .top, spacing: 14) {
                            FolhaDeCalendario(data: marcado.data, urgente: marcado.diasAte <= 7, lado: 40)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(marcado.prazo.titulo)
                                    .font(Tema.fonte(15, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                Text(marcado.prazo.detalhe)
                                    .font(Tema.fonte(12))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(textoDeQuando(marcado.diasAte))
                                    .font(Tema.fonte(12, .medium))
                                    .foregroundStyle(marcado.diasAte <= 7 ? Tema.aviso : Tema.castanho)
                                    .padding(.top, 2)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                    RodapeDeFontes(fontes: prazos.flatMap(\.prazo.fontes).unicos(por: \.url), revistoEm: estado.pacote?.revistoEm ?? "")
                        .padding(.top, 18)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cartao()
            }
        }
    }

    @ViewBuilder
    private var escolhasQuePoupam: some View {
        if !guias.isEmpty {
            SeccaoDoDescobrir(titulo: "Escolhas que poupam") {
                CartaoDeLinhas {
                    ForEach(Array(guias.enumerated()), id: \.element.id) { indice, guia in
                        if indice > 0 { Divisoria(recuo: 66) }
                        NavigationLink(value: guia) { LinhaDeGuia(guia: guia) }
                            .buttonStyle(ToqueDeCartao())
                    }
                }
            }
        }
    }

    /// "-ligarIRS" liga as categorias sugeridas — só para capturas.
    private func prepararParaCapturas() {
        #if DEBUG
        guard CommandLine.arguments.contains("-ligarIRS") else { return }
        for (categoria, tipo) in sugestoes { categoria.deducao = tipo }
        try? contexto.save()
        #endif
    }
}

extension Array {
    /// Sem repetidos, pela ordem em que aparecem.
    func unicos<Chave: Hashable>(por chave: KeyPath<Element, Chave>) -> [Element] {
        var vistas = Set<Chave>()
        return filter { vistas.insert($0[keyPath: chave]).inserted }
    }
}

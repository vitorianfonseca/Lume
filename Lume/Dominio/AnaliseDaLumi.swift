import Foundation

/// As contas por trás das respostas da Lumi: onde se gasta mais, onde se pode
/// poupar e que subscrições rever. Só números sobre uma fotografia dos dados —
/// nenhuma SwiftData e nenhum modelo de linguagem aqui. Tudo o que a Lumi
/// mostra em números vem daqui.
nonisolated enum AnaliseDaLumi {
    // MARK: - A fotografia dos dados

    struct Movimento: Sendable {
        var valor: Decimal
        var tipo: TipoTransacao
        var data: Date
        var categoria: String?
        var loja: String?
        var descricao: String
    }

    struct CategoriaF: Sendable {
        var nome: String
        /// O limite deste mês (base mais reforços), se houver.
        var limite: Decimal?
    }

    struct RecorrenteF: Sendable {
        var id: UUID
        var nome: String
        var valor: Decimal
        var ativa: Bool
        var eSubscricao: Bool
        var fimDaFidelizacao: Date?
        var ultimaPerguntaDeUso: Date?
        /// Os valores pagos, do mais antigo para o mais recente.
        var pagamentos: [Decimal]
    }

    struct MetaF: Sendable {
        var id: UUID
        var nome: String
        var alvo: Decimal
        var poupado: Decimal
        var prazo: Date?
    }

    struct Fotografia: Sendable {
        var movimentos: [Movimento]
        var categorias: [CategoriaF]
        var recorrentes: [RecorrenteF]
        var metas: [MetaF]
        var hoje: Date
        var calendario: Calendar = .current
    }

    // MARK: - Onde gasto mais

    struct Linha: Codable, Equatable, Sendable {
        var nome: String
        var valor: Decimal
        var anterior: Decimal
    }

    struct ResumoDeGastos: Codable, Equatable, Sendable {
        var ano: Int
        var mes: Int
        var total: Decimal
        var totalAnterior: Decimal
        var categorias: [Linha]
        var lojas: [Linha]
    }

    static func gastos(_ f: Fotografia, ano: Int, mes: Int) -> ResumoDeGastos {
        let (anoAnterior, mesAnterior) = mes == 1 ? (ano - 1, 12) : (ano, mes - 1)
        let doMes = despesas(f, ano: ano, mes: mes)
        let doAnterior = despesas(f, ano: anoAnterior, mes: mesAnterior)

        func linhas(_ chave: (Movimento) -> String?, limite: Int) -> [Linha] {
            let atuais = Dictionary(grouping: doMes.compactMap { m in chave(m).map { ($0, m.valor) } }, by: \.0)
                .mapValues { $0.reduce(Decimal.zero) { $0 + $1.1 } }
            let anteriores = Dictionary(grouping: doAnterior.compactMap { m in chave(m).map { ($0, m.valor) } }, by: \.0)
                .mapValues { $0.reduce(Decimal.zero) { $0 + $1.1 } }
            return atuais
                .map { Linha(nome: $0.key, valor: $0.value, anterior: anteriores[$0.key] ?? .zero) }
                .sorted { $0.valor != $1.valor ? $0.valor > $1.valor : $0.nome < $1.nome }
                .prefix(limite)
                .map { $0 }
        }

        return ResumoDeGastos(
            ano: ano,
            mes: mes,
            total: soma(doMes),
            totalAnterior: soma(doAnterior),
            categorias: linhas({ $0.categoria ?? "Sem categoria" }, limite: 6),
            lojas: linhas({ m in m.loja.flatMap { $0.isEmpty ? nil : $0 } }, limite: 5)
        )
    }

    // MARK: - Onde posso poupar

    enum SinalDePoupanca: Codable, Equatable, Sendable {
        case acimaDoLimite(categoria: String, excesso: Decimal)
        case subiu(categoria: String, atual: Decimal, media: Decimal)
        case pequenasCompras(nome: String, vezes: Int, total: Decimal)
        case subscricao(nome: String, porAno: Decimal)

        /// Quanto pesa num ano, para ordenar pelo que mais importa.
        var porAno: Decimal {
            switch self {
            case .acimaDoLimite(_, let excesso): excesso * 12
            case .subiu(_, let atual, let media): (atual - media) * 12
            case .pequenasCompras(_, _, let total): total * 12
            case .subscricao(_, let porAno): porAno
            }
        }
    }

    static func poupancas(_ f: Fotografia) -> [SinalDePoupanca] {
        let (ano, mes) = anoMes(f.hoje, f.calendario)
        let doMes = despesas(f, ano: ano, mes: mes)
        var sinais: [SinalDePoupanca] = []

        let porCategoria = Dictionary(grouping: doMes, by: { $0.categoria ?? "" }).mapValues(soma)

        for categoria in f.categorias {
            guard let limite = categoria.limite, limite > .zero else { continue }
            let gasto = porCategoria[categoria.nome] ?? .zero
            if gasto > limite { sinais.append(.acimaDoLimite(categoria: categoria.nome, excesso: gasto - limite)) }
        }

        // Média dos meses completos anteriores (até três) em que já havia
        // registos: meses antes de a pessoa usar a Lume não contam como zero.
        // Com menos de dois meses de histórico, ainda não há "subida".
        let anteriores = (1...3)
            .map { recuar(ano: ano, mes: mes, meses: $0) }
            .filter { !despesas(f, ano: $0.ano, mes: $0.mes).isEmpty }
        for (nome, atual) in porCategoria where !nome.isEmpty && anteriores.count >= 2 {
            let media = anteriores
                .map { soma(despesas(f, ano: $0.ano, mes: $0.mes).filter { $0.categoria == nome }) }
                .reduce(Decimal.zero, +) / Decimal(anteriores.count)
            guard media > .zero else { continue }
            if atual > media * Decimal(string: "1.2")!, atual - media >= 15,
               !sinais.contains(where: { if case .acimaDoLimite(nome, _) = $0 { true } else { false } }) {
                sinais.append(.subiu(categoria: nome, atual: atual, media: arredondar(media)))
            }
        }

        let pequenas = doMes.filter { $0.valor <= 6 }
        let grupos = Dictionary(grouping: pequenas) { m -> String in
            let nome = (m.loja?.isEmpty == false ? m.loja! : m.descricao).trimmingCharacters(in: .whitespaces)
            return nome.lowercased()
        }
        for (chave, compras) in grupos where !chave.isEmpty && compras.count >= 6 {
            let nome = (compras.first?.loja?.isEmpty == false ? compras.first!.loja! : compras.first!.descricao)
            sinais.append(.pequenasCompras(nome: nome, vezes: compras.count, total: soma(compras)))
        }

        for veredicto in subscricoes(f) where veredicto.rever {
            sinais.append(.subscricao(nome: veredicto.nome, porAno: veredicto.porAno))
        }

        return sinais.sorted { $0.porAno > $1.porAno }
    }

    // MARK: - Subscrições

    enum MotivoDeRevisao: Codable, Equatable, Sendable {
        case subiuPreco(de: Decimal, para: Decimal)
        case fidelizacaoAcaba(Date)
        case semConfirmarUso
        case repetida(com: String)
    }

    struct VeredictoDeSubscricao: Codable, Equatable, Identifiable, Sendable {
        var id: UUID
        var nome: String
        var porMes: Decimal
        var porAno: Decimal
        var motivos: [MotivoDeRevisao]
        var rever: Bool { !motivos.isEmpty }
    }

    /// Serviços que fazem o mesmo: ter dois do mesmo grupo é pagar a dobrar.
    static let gruposDeServicos: [[String]] = [
        ["netflix", "hbo", "disney", "prime video", "skyshowtime", "apple tv", "filmin"],
        ["spotify", "apple music", "youtube music", "deezer", "tidal"],
        ["icloud", "google one", "dropbox", "onedrive"],
    ]

    static func subscricoes(_ f: Fotografia) -> [VeredictoDeSubscricao] {
        let ativas = f.recorrentes.filter { $0.eSubscricao && $0.ativa }
        func grupo(_ nome: String) -> Int? {
            let n = nome.lowercased()
            return gruposDeServicos.firstIndex { $0.contains { n.contains($0) } }
        }

        return ativas.map { r in
            var motivos: [MotivoDeRevisao] = []
            if let subida = AnaliseDeRecorrentes.detetarSubida(pagamentosOrdenados: r.pagamentos) {
                motivos.append(.subiuPreco(de: subida.valorAntes, para: subida.valorDepois))
            }
            if let fim = r.fimDaFidelizacao, fim >= f.hoje, fim.timeIntervalSince(f.hoje) <= 45 * 86_400 {
                motivos.append(.fidelizacaoAcaba(fim))
            }
            if AnaliseDeRecorrentes.usoPorConfirmar(eSubscricao: true, ativa: true, ultimaPergunta: r.ultimaPerguntaDeUso, hoje: f.hoje) {
                motivos.append(.semConfirmarUso)
            }
            if let g = grupo(r.nome), let outra = ativas.first(where: { $0.id != r.id && grupo($0.nome) == g }) {
                motivos.append(.repetida(com: outra.nome))
            }
            return VeredictoDeSubscricao(
                id: r.id, nome: r.nome, porMes: r.valor,
                porAno: AnaliseDeRecorrentes.custoAnual(r.valor), motivos: motivos
            )
        }
        .sorted { a, b in a.rever != b.rever ? a.rever : a.porAno > b.porAno }
    }

    // MARK: - Factos para as perguntas livres

    /// Um resumo em texto dos últimos 6 meses, para o modelo responder só a
    /// partir do que a Lume calculou. Em português, com valores em euros.
    static func factos(_ f: Fotografia) -> String {
        let (ano, mes) = anoMes(f.hoje, f.calendario)
        var linhas = ["Hoje: \(f.hoje.formatted(.iso8601.year().month().day()))."]
        for recuo in 0..<6 {
            let (a, m) = recuar(ano: ano, mes: mes, meses: recuo)
            let resumo = gastos(f, ano: a, mes: m)
            let receitas = f.movimentos
                .filter { $0.tipo == .receita && anoMes($0.data, f.calendario) == (a, m) }
                .reduce(Decimal.zero) { $0 + $1.valor }
            var linha = "\(a)-\(String(format: "%02d", m)): despesas \(euros(resumo.total)) €, receitas \(euros(receitas)) €"
            if !resumo.categorias.isEmpty {
                linha += ". Por categoria: " + resumo.categorias.map { "\($0.nome) \(euros($0.valor)) €" }.joined(separator: ", ")
            }
            if !resumo.lojas.isEmpty {
                linha += ". Por loja: " + resumo.lojas.map { "\($0.nome) \(euros($0.valor)) €" }.joined(separator: ", ")
            }
            linhas.append(linha + ".")
        }
        let limites = f.categorias.compactMap { c in c.limite.map { "\(c.nome) \(euros($0)) €" } }
        if !limites.isEmpty { linhas.append("Limites deste mês: " + limites.joined(separator: ", ") + ".") }
        let subscricoes = f.recorrentes.filter(\.ativa).map { "\($0.nome) \(euros($0.valor)) €/mês" + ($0.eSubscricao ? " (subscrição)" : "") }
        if !subscricoes.isEmpty { linhas.append("Contas fixas e subscrições ativas: " + subscricoes.joined(separator: ", ") + ".") }
        let metas = f.metas.map { "\($0.nome): \(euros($0.poupado)) de \(euros($0.alvo)) €" }
        if !metas.isEmpty { linhas.append("Metas: " + metas.joined(separator: ", ") + ".") }
        return linhas.joined(separator: "\n")
    }

    static func euros(_ valor: Decimal) -> String {
        valor.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")).grouping(.never))
    }

    // MARK: - Ajudantes

    static func despesas(_ f: Fotografia, ano: Int, mes: Int) -> [Movimento] {
        f.movimentos.filter {
            $0.tipo == .despesa && anoMes($0.data, f.calendario) == (ano, mes)
        }
    }

    static func anoMes(_ data: Date, _ calendario: Calendar) -> (Int, Int) {
        (calendario.component(.year, from: data), calendario.component(.month, from: data))
    }

    static func recuar(ano: Int, mes: Int, meses: Int) -> (ano: Int, mes: Int) {
        let total = ano * 12 + (mes - 1) - meses
        return (total / 12, total % 12 + 1)
    }

    private static func soma(_ movimentos: [Movimento]) -> Decimal {
        movimentos.reduce(.zero) { $0 + $1.valor }
    }

    private static func arredondar(_ valor: Decimal) -> Decimal {
        var entrada = valor
        var saida = Decimal()
        NSDecimalRound(&saida, &entrada, 2, .plain)
        return saida
    }
}

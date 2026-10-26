import Foundation

// O pacote de país: perguntas, direitos, verificações, prazos, guias e
// parâmetros (IAS, escalões, tetos) de um país, como dados. O motor é igual
// para todos os países; a lei de cada um vive aqui, com fonte e data.

nonisolated struct Fonte: Codable, Hashable, Sendable {
    let titulo: String
    let url: URL
}

nonisolated enum EstadoDaRegra: String, Codable, Sendable {
    case confirmada, porConfirmar
}

/// Os temas do separador Descobrir. (`Tema` já é o nome do tema visual da app.)
nonisolated enum TemaDoDescobrir: String, Codable, CaseIterable, Identifiable, Sendable {
    case apoios, recupera, irs, trabalho, casa, poupar, momentos, contratos, protecao, explica

    var id: String { rawValue }

    var titulo: String {
        switch self {
        case .apoios: String(localized: "Apoios e direitos")
        case .recupera: String(localized: "Recupera")
        case .irs: String(localized: "IRS")
        case .trabalho: String(localized: "Trabalho e empresa")
        case .casa: String(localized: "Casa")
        case .poupar: String(localized: "Poupar e investir")
        case .momentos: String(localized: "Momentos de vida")
        case .contratos: String(localized: "Contratos e consumo")
        case .protecao: String(localized: "Proteção")
        case .explica: String(localized: "Explica-me isto")
        }
    }

    var simbolo: String {
        switch self {
        case .apoios: "hand.raised"
        case .recupera: "arrow.uturn.backward.circle"
        case .irs: "doc.text"
        case .trabalho: "briefcase"
        case .casa: "house"
        case .poupar: "leaf"
        case .momentos: "sparkles"
        case .contratos: "signature"
        case .protecao: "shield"
        case .explica: "text.viewfinder"
        }
    }
}

/// Uma regra que se mostra à pessoa: escondida enquanto não estiver
/// confirmada numa fonte oficial, e marcada "a rever" depois da validade.
nonisolated protocol RegraPublicada {
    var estado: EstadoDaRegra { get }
    var validaAte: String? { get }
}

extension RegraPublicada {
    func aRever(hoje: Date, calendario: Calendar = .current) -> Bool {
        guard let validaAte, let limite = DataDoPacote.ler(validaAte, calendario: calendario) else { return false }
        return limite < calendario.startOfDay(for: hoje)
    }
}

/// As datas do pacote vêm como "aaaa-mm-dd".
nonisolated enum DataDoPacote {
    static func ler(_ texto: String, calendario: Calendar) -> Date? {
        let partes = texto.split(separator: "-").compactMap { Int($0) }
        guard partes.count == 3 else { return nil }
        return calendario.date(from: DateComponents(year: partes[0], month: partes[1], day: partes[2]))
    }

    /// Um dia do calendário (ex.: a data de nascimento) guarda-se ao meio-dia:
    /// assim continua o mesmo dia visto de outro fuso horário.
    static func diaCivil(_ data: Date, calendario: Calendar) -> Date {
        var dia = calendario.dateComponents([.year, .month, .day], from: data)
        dia.hour = 12
        return calendario.date(from: dia) ?? data
    }
}

nonisolated struct Estimativa: Decodable, Hashable, Sendable {
    var minimo: Decimal?
    var maximo: Decimal
    /// "mes", "ano" ou "unico".
    var periodo: String

    private enum Chaves: String, CodingKey { case minimo, maximo, periodo }

    init(minimo: Decimal? = nil, maximo: Decimal, periodo: String) {
        self.minimo = minimo
        self.maximo = maximo
        self.periodo = periodo
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        minimo = try c.decodeIfPresent(String.self, forKey: .minimo).flatMap(PacoteDePais.decimal)
        guard let maximo = PacoteDePais.decimal(try c.decode(String.self, forKey: .maximo)) else {
            throw DecodingError.dataCorruptedError(forKey: .maximo, in: c, debugDescription: "Valor inválido.")
        }
        self.maximo = maximo
        periodo = try c.decodeIfPresent(String.self, forKey: .periodo) ?? "unico"
    }

    /// O valor máximo num ano: um apoio mensal conta doze vezes.
    var maximoAnual: Decimal {
        periodo == "mes" ? maximo * 12 : maximo
    }
}

nonisolated enum TipoDePergunta: String, Codable, Sendable {
    case escolha, multipla, numero, data, simNao
}

nonisolated struct Pergunta: Decodable, Identifiable, Hashable, Sendable {
    struct Opcao: Decodable, Hashable, Identifiable, Sendable {
        let id: String
        let texto: String
    }

    let id: String
    let bloco: String
    let texto: String
    var ajuda: String?
    let tipo: TipoDePergunta
    var opcoes: [Opcao] = []
    var mostrarSe: Condicao?
    var permiteNaoSei = true

    private enum Chaves: String, CodingKey { case id, bloco, texto, ajuda, tipo, opcoes, mostrarSe, permiteNaoSei }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        id = try c.decode(String.self, forKey: .id)
        bloco = try c.decode(String.self, forKey: .bloco)
        texto = try c.decode(String.self, forKey: .texto)
        ajuda = try c.decodeIfPresent(String.self, forKey: .ajuda)
        tipo = try c.decode(TipoDePergunta.self, forKey: .tipo)
        opcoes = try c.decodeIfPresent([Opcao].self, forKey: .opcoes) ?? []
        mostrarSe = try c.decodeIfPresent(Condicao.self, forKey: .mostrarSe)
        permiteNaoSei = try c.decodeIfPresent(Bool.self, forKey: .permiteNaoSei) ?? true
    }
}

nonisolated struct CondicaoQuase: Decodable, Hashable, Sendable {
    let condicao: Condicao
    let passoEmFalta: String
}

nonisolated struct Direito: Decodable, Identifiable, Hashable, Sendable, RegraPublicada {
    let id: String
    let tema: TemaDoDescobrir
    let titulo: String
    let resumo: String
    let condicao: Condicao
    var quase: [CondicaoQuase] = []
    var futuro: Condicao?
    var futuroTexto: String?
    var estimativa: Estimativa?
    var passos: [String] = []
    var documentos: [String] = []
    var prazo: String?
    var fontes: [Fonte] = []
    let revistoEm: String
    var validaAte: String?
    let estado: EstadoDaRegra

    private enum Chaves: String, CodingKey {
        case id, tema, titulo, resumo, condicao, quase, futuro, futuroTexto, estimativa, passos, documentos, prazo, fontes, revistoEm, validaAte, estado
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        id = try c.decode(String.self, forKey: .id)
        tema = try c.decode(TemaDoDescobrir.self, forKey: .tema)
        titulo = try c.decode(String.self, forKey: .titulo)
        resumo = try c.decode(String.self, forKey: .resumo)
        condicao = try c.decode(Condicao.self, forKey: .condicao)
        quase = try c.decodeIfPresent([CondicaoQuase].self, forKey: .quase) ?? []
        futuro = try c.decodeIfPresent(Condicao.self, forKey: .futuro)
        futuroTexto = try c.decodeIfPresent(String.self, forKey: .futuroTexto)
        estimativa = try c.decodeIfPresent(Estimativa.self, forKey: .estimativa)
        passos = try c.decodeIfPresent([String].self, forKey: .passos) ?? []
        documentos = try c.decodeIfPresent([String].self, forKey: .documentos) ?? []
        prazo = try c.decodeIfPresent(String.self, forKey: .prazo)
        fontes = try c.decodeIfPresent([Fonte].self, forKey: .fontes) ?? []
        revistoEm = try c.decode(String.self, forKey: .revistoEm)
        validaAte = try c.decodeIfPresent(String.self, forKey: .validaAte)
        estado = try c.decode(EstadoDaRegra.self, forKey: .estado)
    }
}

nonisolated struct Verificacao: Decodable, Identifiable, Hashable, Sendable, RegraPublicada {
    let id: String
    let titulo: String
    let porque: String
    var comoVerificar: [String] = []
    var valorPossivel: Estimativa?
    var mostrarSe: Condicao?
    var fontes: [Fonte] = []
    let revistoEm: String
    var validaAte: String?
    let estado: EstadoDaRegra

    private enum Chaves: String, CodingKey {
        case id, titulo, porque, comoVerificar, valorPossivel, mostrarSe, fontes, revistoEm, validaAte, estado
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        id = try c.decode(String.self, forKey: .id)
        titulo = try c.decode(String.self, forKey: .titulo)
        porque = try c.decode(String.self, forKey: .porque)
        comoVerificar = try c.decodeIfPresent([String].self, forKey: .comoVerificar) ?? []
        valorPossivel = try c.decodeIfPresent(Estimativa.self, forKey: .valorPossivel)
        mostrarSe = try c.decodeIfPresent(Condicao.self, forKey: .mostrarSe)
        fontes = try c.decodeIfPresent([Fonte].self, forKey: .fontes) ?? []
        revistoEm = try c.decode(String.self, forKey: .revistoEm)
        validaAte = try c.decodeIfPresent(String.self, forKey: .validaAte)
        estado = try c.decode(EstadoDaRegra.self, forKey: .estado)
    }
}

/// Um prazo que se repete todos os anos (dia fixo ou último dia do mês).
nonisolated struct PrazoAnual: Decodable, Identifiable, Hashable, Sendable, RegraPublicada {
    let id: String
    let titulo: String
    let detalhe: String
    var tema: TemaDoDescobrir = .irs
    let mes: Int
    var dia: Int = 1
    var ultimoDiaDoMes = false
    /// Um prazo que só existe num ano (ex.: o fim de um programa).
    var ano: Int?
    var mostrarSe: Condicao?
    var fontes: [Fonte] = []
    let revistoEm: String
    var validaAte: String?
    let estado: EstadoDaRegra

    private enum Chaves: String, CodingKey {
        case id, titulo, detalhe, tema, mes, dia, ultimoDiaDoMes, ano, mostrarSe, fontes, revistoEm, validaAte, estado
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        id = try c.decode(String.self, forKey: .id)
        titulo = try c.decode(String.self, forKey: .titulo)
        detalhe = try c.decode(String.self, forKey: .detalhe)
        tema = try c.decodeIfPresent(TemaDoDescobrir.self, forKey: .tema) ?? .irs
        mes = try c.decode(Int.self, forKey: .mes)
        dia = try c.decodeIfPresent(Int.self, forKey: .dia) ?? 1
        ultimoDiaDoMes = try c.decodeIfPresent(Bool.self, forKey: .ultimoDiaDoMes) ?? false
        ano = try c.decodeIfPresent(Int.self, forKey: .ano)
        mostrarSe = try c.decodeIfPresent(Condicao.self, forKey: .mostrarSe)
        fontes = try c.decodeIfPresent([Fonte].self, forKey: .fontes) ?? []
        revistoEm = try c.decode(String.self, forKey: .revistoEm)
        validaAte = try c.decodeIfPresent(String.self, forKey: .validaAte)
        estado = try c.decode(EstadoDaRegra.self, forKey: .estado)
    }
}

nonisolated struct Guia: Decodable, Identifiable, Hashable, Sendable, RegraPublicada {
    struct Seccao: Decodable, Hashable, Sendable {
        let titulo: String
        let texto: String
    }

    let id: String
    let tema: TemaDoDescobrir
    let titulo: String
    let resumo: String
    var seccoes: [Seccao] = []
    var checklist: [String] = []
    var fontes: [Fonte] = []
    let revistoEm: String
    var validaAte: String?
    let estado: EstadoDaRegra

    private enum Chaves: String, CodingKey {
        case id, tema, titulo, resumo, seccoes, checklist, fontes, revistoEm, validaAte, estado
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        id = try c.decode(String.self, forKey: .id)
        tema = try c.decode(TemaDoDescobrir.self, forKey: .tema)
        titulo = try c.decode(String.self, forKey: .titulo)
        resumo = try c.decode(String.self, forKey: .resumo)
        seccoes = try c.decodeIfPresent([Seccao].self, forKey: .seccoes) ?? []
        checklist = try c.decodeIfPresent([String].self, forKey: .checklist) ?? []
        fontes = try c.decodeIfPresent([Fonte].self, forKey: .fontes) ?? []
        revistoEm = try c.decode(String.self, forKey: .revistoEm)
        validaAte = try c.decodeIfPresent(String.self, forKey: .validaAte)
        estado = try c.decode(EstadoDaRegra.self, forKey: .estado)
    }
}

nonisolated struct PacoteDePais: Decodable, Sendable {
    let pais: String
    let versao: Int
    let revistoEm: String
    var parametros: [String: Decimal] = [:]
    var perguntas: [Pergunta] = []
    var direitos: [Direito] = []
    var verificacoes: [Verificacao] = []
    var prazos: [PrazoAnual] = []
    var guias: [Guia] = []

    private enum Chaves: String, CodingKey {
        case pais, versao, revistoEm, parametros, perguntas, direitos, verificacoes, prazos, guias
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Chaves.self)
        pais = try c.decode(String.self, forKey: .pais)
        versao = try c.decode(Int.self, forKey: .versao)
        revistoEm = try c.decode(String.self, forKey: .revistoEm)
        let textos = try c.decodeIfPresent([String: String].self, forKey: .parametros) ?? [:]
        parametros = try textos.reduce(into: [:]) { resultado, par in
            guard let valor = Self.decimal(par.value) else {
                throw DecodingError.dataCorruptedError(forKey: .parametros, in: c, debugDescription: "Parâmetro \(par.key) inválido.")
            }
            resultado[par.key] = valor
        }
        perguntas = try c.decodeIfPresent([Pergunta].self, forKey: .perguntas) ?? []
        direitos = try c.decodeIfPresent([Direito].self, forKey: .direitos) ?? []
        verificacoes = try c.decodeIfPresent([Verificacao].self, forKey: .verificacoes) ?? []
        prazos = try c.decodeIfPresent([PrazoAnual].self, forKey: .prazos) ?? []
        guias = try c.decodeIfPresent([Guia].self, forKey: .guias) ?? []
    }

    /// Só o que está confirmado numa fonte oficial chega à pessoa.
    func visiveis<T: RegraPublicada>(_ itens: [T]) -> [T] {
        itens.filter { $0.estado == .confirmada }
    }

    static func decimal(_ texto: String) -> Decimal? {
        Decimal(string: texto, locale: Locale(identifier: "en_US_POSIX"))
    }
}

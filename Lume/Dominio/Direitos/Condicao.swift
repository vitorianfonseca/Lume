import Foundation

/// Lógica de três valores: quando falta uma resposta (ou é "não sei"), o
/// resultado é desconhecido — e um direito desconhecido aparece como
/// "talvez", nunca escondido nem dado como certo.
nonisolated enum Verdade: Equatable, Sendable {
    case sim, nao, desconhecido

    static func && (a: Verdade, b: Verdade) -> Verdade {
        if a == .nao || b == .nao { return .nao }
        if a == .desconhecido || b == .desconhecido { return .desconhecido }
        return .sim
    }

    static func || (a: Verdade, b: Verdade) -> Verdade {
        if a == .sim || b == .sim { return .sim }
        if a == .desconhecido || b == .desconhecido { return .desconhecido }
        return .nao
    }

    static prefix func ! (a: Verdade) -> Verdade {
        switch a {
        case .sim: .nao
        case .nao: .sim
        case .desconhecido: .desconhecido
        }
    }
}

/// Uma condição sobre as respostas, escrita no pacote de país em JSON:
/// `{"todas":[...]}`, `{"igual":["situacao","estudante"]}`,
/// `{"menorQue":["idade","36"]}`. Só dados, nunca código vindo de fora.
nonisolated indirect enum Condicao: Decodable, Hashable, Sendable {
    case todas([Condicao])
    case alguma([Condicao])
    case nao(Condicao)
    case igual(campo: String, valor: String)
    case em(campo: String, valores: [String])
    case contem(campo: String, valor: String)
    case menorQue(campo: String, valor: Decimal)
    case maiorOuIgual(campo: String, valor: Decimal)
    case verdadeiro(campo: String)
    case respondido(campo: String)

    private struct Chave: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    struct ErroDeCondicao: Error, CustomStringConvertible {
        let description: String
    }

    init(from decoder: Decoder) throws {
        let contentor = try decoder.container(keyedBy: Chave.self)
        guard let chave = contentor.allKeys.first, contentor.allKeys.count == 1 else {
            throw ErroDeCondicao(description: "Uma condição tem exatamente uma chave.")
        }
        func par() throws -> (String, String) {
            let valores = try contentor.decode([String].self, forKey: chave)
            guard valores.count == 2 else { throw ErroDeCondicao(description: "\(chave.stringValue) leva [campo, valor].") }
            return (valores[0], valores[1])
        }
        func numero(_ texto: String) throws -> Decimal {
            guard let valor = Decimal(string: texto, locale: Locale(identifier: "en_US_POSIX")) else {
                throw ErroDeCondicao(description: "\"\(texto)\" não é um número.")
            }
            return valor
        }

        switch chave.stringValue {
        case "todas": self = .todas(try contentor.decode([Condicao].self, forKey: chave))
        case "alguma": self = .alguma(try contentor.decode([Condicao].self, forKey: chave))
        case "nao": self = .nao(try contentor.decode(Condicao.self, forKey: chave))
        case "igual": let (c, v) = try par(); self = .igual(campo: c, valor: v)
        case "contem": let (c, v) = try par(); self = .contem(campo: c, valor: v)
        case "menorQue": let (c, v) = try par(); self = .menorQue(campo: c, valor: try numero(v))
        case "maiorOuIgual": let (c, v) = try par(); self = .maiorOuIgual(campo: c, valor: try numero(v))
        case "verdadeiro": self = .verdadeiro(campo: try contentor.decode(String.self, forKey: chave))
        case "respondido": self = .respondido(campo: try contentor.decode(String.self, forKey: chave))
        case "em":
            var lista = try contentor.nestedUnkeyedContainer(forKey: chave)
            let campo = try lista.decode(String.self)
            self = .em(campo: campo, valores: try lista.decode([String].self))
        default:
            throw ErroDeCondicao(description: "Condição desconhecida: \(chave.stringValue).")
        }
    }

    func avaliar(_ respostas: Respostas) -> Verdade {
        switch self {
        case .todas(let condicoes):
            condicoes.reduce(.sim) { $0 && $1.avaliar(respostas) }
        case .alguma(let condicoes):
            condicoes.reduce(.nao) { $0 || $1.avaliar(respostas) }
        case .nao(let condicao):
            !condicao.avaliar(respostas)
        // Numa pergunta de várias opções ("estudante" e "a trabalhar"),
        // `igual` é "escolheu esta" e `em` é "escolheu alguma destas".
        case .igual(let campo, let valor):
            if case .opcoes(let lista) = respostas[campo] { lista.contains(valor) ? .sim : .nao }
            else { Self.texto(respostas[campo]).map { $0 == valor ? .sim : .nao } ?? .desconhecido }
        case .em(let campo, let valores):
            if case .opcoes(let lista) = respostas[campo] { lista.contains(where: valores.contains) ? .sim : .nao }
            else { Self.texto(respostas[campo]).map { valores.contains($0) ? .sim : .nao } ?? .desconhecido }
        case .contem(let campo, let valor):
            switch respostas[campo] {
            case .opcoes(let lista): lista.contains(valor) ? .sim : .nao
            // Respondida antes de a pergunta passar a aceitar várias.
            case .texto(let texto): texto == valor ? .sim : .nao
            default: .desconhecido
            }
        case .menorQue(let campo, let limite):
            Self.numero(respostas[campo]).map { $0 < limite ? .sim : .nao } ?? .desconhecido
        case .maiorOuIgual(let campo, let limite):
            Self.numero(respostas[campo]).map { $0 >= limite ? .sim : .nao } ?? .desconhecido
        case .verdadeiro(let campo):
            switch respostas[campo] {
            case .booleano(let valor): valor ? .sim : .nao
            default: .desconhecido
            }
        case .respondido(let campo):
            respostas[campo] == nil ? .nao : .sim
        }
    }

    /// Os campos que a condição lê — para validar o pacote e explicar
    /// "porque aparece".
    var campos: Set<String> {
        switch self {
        case .todas(let lista), .alguma(let lista): lista.reduce(into: Set()) { $0.formUnion($1.campos) }
        case .nao(let condicao): condicao.campos
        case .igual(let campo, _), .em(let campo, _), .contem(let campo, _),
             .menorQue(let campo, _), .maiorOuIgual(let campo, _),
             .verdadeiro(let campo), .respondido(let campo):
            [campo]
        }
    }

    private static func texto(_ valor: ValorDeResposta?) -> String? {
        switch valor {
        case .texto(let texto): texto
        case .booleano(let valor): valor ? "sim" : "nao"
        default: nil
        }
    }

    private static func numero(_ valor: ValorDeResposta?) -> Decimal? {
        if case .numero(let numero) = valor { return numero }
        return nil
    }
}

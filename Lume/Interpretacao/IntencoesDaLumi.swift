import Foundation
import FoundationModels

/// De que mês fala a pessoa.
nonisolated enum PeriodoDaLumi: Codable, Equatable, Hashable, Sendable {
    case esteMes
    case mesPassado
    case mes(ano: Int, mes: Int)

    func anoMes(hoje: Date, calendario: Calendar = .current) -> (ano: Int, mes: Int) {
        let ano = calendario.component(.year, from: hoje)
        let mes = calendario.component(.month, from: hoje)
        switch self {
        case .esteMes: return (ano, mes)
        case .mesPassado: return AnaliseDaLumi.recuar(ano: ano, mes: mes, meses: 1)
        case .mes(let a, let m): return (a, m)
        }
    }
}

/// O que a pessoa pediu à Lumi. Quem percebe é um modelo (ou as regras);
/// quem responde é sempre Swift, com os dados reais.
nonisolated enum IntencaoDaLumi: Equatable, Sendable {
    case gastos(PeriodoDaLumi)
    case poupar
    case subscricoes
    /// O nome da subscrição, já igual a uma das recorrentes, se se percebeu qual.
    case cancelar(String?)
    /// O dinheiro que entrou, se foi dito.
    case repartir(Decimal?)
    case organizarMes
    /// Ir buscar documentos ao banco de documentos (o pedido, tal e qual).
    case documentos(String)
    case perguntaLivre(String)
    case ola
    case foraDoAmbito
}

nonisolated protocol ClassificadorDaLumi: Sendable {
    func classificar(_ texto: String, subscricoes: [String], hoje: Date) async throws -> IntencaoDaLumi
}

// MARK: - Regras (funcionam sempre, sem rede nem modelo)

nonisolated struct ClassificadorPorRegras: ClassificadorDaLumi {
    func classificar(_ texto: String, subscricoes: [String], hoje: Date) async throws -> IntencaoDaLumi {
        Self.classificar(texto, subscricoes: subscricoes, hoje: hoje)
    }

    static let meses: [(Int, [String])] = [
        (1, ["janeiro", "january"]), (2, ["fevereiro", "february"]), (3, ["marco", "march"]),
        (4, ["abril", "april"]), (5, ["maio", "may"]), (6, ["junho", "june"]),
        (7, ["julho", "july"]), (8, ["agosto", "august"]), (9, ["setembro", "september"]),
        (10, ["outubro", "october"]), (11, ["novembro", "november"]), (12, ["dezembro", "december"]),
    ]

    static func classificar(_ texto: String, subscricoes: [String], hoje: Date, calendario: Calendar = .current) -> IntencaoDaLumi {
        let t = normalizar(texto)
        func tem(_ palavras: [String]) -> Bool { palavras.contains { t.contains($0) } }

        let saudacoes = ["ola", "oi", "bom dia", "boa tarde", "boa noite", "hello", "hi", "hey", "obrigado", "obrigada", "thanks", "thank you"]
        let limpo = t.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        if saudacoes.contains(where: { limpo == $0 || limpo.hasPrefix($0 + " ") }) && limpo.split(separator: " ").count <= 3 {
            return .ola
        }

        if tem(["cancel"]) {
            let nome = subscricoes.first { t.contains(normalizar($0)) }
            return .cancelar(nome)
        }

        // Documentos antes de tudo o resto: "a fatura de 43,87 €" é para
        // encontrar, não dinheiro que entrou.
        if tem(Self.pistasDeDocumento) { return .documentos(texto) }

        let valor = valorNoTexto(t)
        if tem(["recebi", "ganhei", "entrou", "entraram", "recebemos", "received", "earned"]) {
            return .repartir(valor)
        }
        if valor != nil, tem(["got ", "extra", "a mais", "bonus", "premio"]) {
            return .repartir(valor)
        }
        if valor != nil, tem(["reparte", "distribui", "organiza", "divide", "split"]) {
            return .repartir(valor)
        }

        if tem(["subscri", "assinatura"]) { return .subscricoes }
        if tem(["poup", "save", "saving", "economiz", "cortar", "cut back"]) {
            // "Com 700 €, quanto consigo poupar?" é uma pergunta com números e
            // um cenário, não o atalho "Onde posso poupar?".
            let cenario = valor != nil || tem(["quanto", "how much", "se eu", "if i", "estudante", "student", "por mes", "per month", "consigo", "conseguia"])
            return cenario ? .perguntaLivre(texto) : .poupar
        }

        if tem(["gast", "spend", "spent", "despes"]) {
            if tem(["mes passado", "ultimo mes", "last month"]) { return .gastos(.mesPassado) }
            let ano = calendario.component(.year, from: hoje)
            let mesAtual = calendario.component(.month, from: hoje)
            // Palavras inteiras: «maior» não é maio, e «May?» no fim conta.
            if let mes = meses.first(where: { m in m.1.contains { t.range(of: "\\b\($0)\\b", options: .regularExpression) != nil } })?.0 {
                return .gastos(.mes(ano: mes > mesAtual ? ano - 1 : ano, mes: mes))
            }
            return .gastos(.esteMes)
        }

        // "E no mês passado?" — a sugestão depois de "Onde gasto mais?".
        if tem(["mes passado", "ultimo mes", "last month"]) { return .gastos(.mesPassado) }

        if tem(["organiz", "divid", "distribu", "orcament", "budget", "plane", "plan my"]) { return .organizarMes }

        if tem(["quanto", "how much", "€", "euro", "loja", "categoria", "dinheiro", "money", "saldo", "balance", "conta"]) {
            return .perguntaLivre(texto)
        }
        return .foraDoAmbito
    }

    /// "10 €", "10,50 euros", "1.250 €", "1 250", "1,250.50" → o valor. O
    /// último separador seguido de 1 ou 2 algarismos é o decimal; seguido de
    /// 3, é de milhares — "1.250" nunca vira 1,25 €.
    static func valorNoTexto(_ texto: String) -> Decimal? {
        let padrao = #"\d{1,3}(?:[., \u{00A0}]\d{3})+(?:[.,]\d{1,2})?(?!\d)|\d+(?:[.,]\d{1,2})?"#
        guard let intervalo = texto.range(of: padrao, options: .regularExpression) else { return nil }
        var numero = String(texto[intervalo]).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
        if let ultimo = numero.lastIndex(where: { $0 == "." || $0 == "," }) {
            let depois = numero.distance(from: ultimo, to: numero.endIndex) - 1
            let inteiro = numero[..<ultimo].filter(\.isNumber)
            numero = depois <= 2 ? inteiro + "." + numero[numero.index(after: ultimo)...] : numero.filter(\.isNumber)
        }
        guard let valor = Decimal(string: numero, locale: Locale(identifier: "en_US_POSIX")), valor > .zero else { return nil }
        return valor
    }

    static let pistasDeDocumento = [
        "document", "digitaliz", "fatura", "factura", "contrato", "apolice", "declarac", "extrato",
        "comprovativo", "certificado", "invoice", "receipt", "contract", "papeis", "recibo",
    ]

    static func normalizar(_ texto: String) -> String {
        texto.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_PT"))
    }
}

// MARK: - O que o modelo devolve (partilhado pelo Claude e pelo iPhone)

nonisolated enum PedidoDeIntencao {
    static let intencoes = ["gastos", "poupar", "subscricoes", "cancelar", "repartir", "organizarMes", "documentos", "perguntaLivre", "ola", "foraDoAmbito"]

    static func instrucoes(subscricoes: [String], hoje: Date) -> String {
        let data = hoje.formatted(.iso8601.year().month().day())
        return """
            És a Lumi, a assistente da Lume, uma app de finanças pessoais. Classificas o pedido \
            da pessoa numa intenção. Não respondes ao pedido e não fazes contas. Hoje é \(data).

            Intenções:
            - gastos: onde/quanto gasta, por categoria ou no total, num mês. periodo: esteMes, mesPassado \
            ou mes (com mes em AAAA-MM).
            - poupar: só o pedido curto "onde posso poupar/cortar" nos gastos que já tem, sem valores \
            nem cenários.
            - subscricoes: que subscrições valem ou não a pena.
            - cancelar: quer cancelar uma subscrição; subscricao = o nome, escolhido desta lista se \
            houver: \(subscricoes.joined(separator: ", ")).
            - repartir: recebeu dinheiro extra a meio do mês e quer distribuí-lo; valor = só dígitos e \
            ponto decimal, vazio se não disse.
            - organizarMes: organizar/dividir o dinheiro do mês todo, o orçamento.
            - documentos: encontrar um documento guardado (fatura, recibo, contrato, apólice, extrato, \
            declaração de IRS, garantia…).
            - perguntaLivre: qualquer outra pergunta sobre o dinheiro dela — uma loja, um valor, uma \
            comparação, um cenário ou uma conta ("com 700 € quanto consigo poupar?", "se eu \
            comprar um carro…", "quanto devo pôr de parte?"), conselhos e seguimentos da conversa.
            - ola: cumprimento ou agradecimento.
            - foraDoAmbito: nada a ver com o dinheiro da pessoa.
            Campos que não se aplicam vêm vazios.
            """
    }

    static func intencao(intencao: String, periodo: String, mes: String, valor: String, subscricao: String, texto: String, subscricoes: [String]) -> IntencaoDaLumi? {
        switch intencao {
        case "gastos":
            switch periodo {
            case "mesPassado": return .gastos(.mesPassado)
            case "mes":
                let partes = mes.split(separator: "-").compactMap { Int($0) }
                if partes.count == 2, (1...12).contains(partes[1]) { return .gastos(.mes(ano: partes[0], mes: partes[1])) }
                return .gastos(.esteMes)
            default: return .gastos(.esteMes)
            }
        case "poupar": return .poupar
        case "subscricoes": return .subscricoes
        case "cancelar":
            let pedido = ClassificadorPorRegras.normalizar(subscricao)
            let nome = pedido.isEmpty ? nil : subscricoes.first {
                let n = ClassificadorPorRegras.normalizar($0)
                return n == pedido || n.contains(pedido) || pedido.contains(n)
            }
            return .cancelar(nome)
        case "repartir":
            // O valor lê-se sempre do que a pessoa escreveu, nunca do modelo.
            return .repartir(ClassificadorPorRegras.valorNoTexto(texto))
        case "organizarMes": return .organizarMes
        case "documentos": return .documentos(texto)
        case "perguntaLivre": return .perguntaLivre(texto)
        case "ola": return .ola
        case "foraDoAmbito": return .foraDoAmbito
        default: return nil
        }
    }
}

nonisolated enum ErroDaLumi: Error {
    case semResposta(String)
}

// MARK: - Claude

nonisolated struct ClassificadorClaude: ClassificadorDaLumi {
    let chave: String
    var modelo = "claude-opus-5"

    struct Classificacao: Decodable {
        var intencao: String
        var periodo: String
        var mes: String
        var valor: String
        var subscricao: String
    }

    func classificar(_ texto: String, subscricoes: [String], hoje: Date) async throws -> IntencaoDaLumi {
        let esquema: [String: Any] = [
            "type": "object",
            "properties": [
                "intencao": ["type": "string", "enum": PedidoDeIntencao.intencoes],
                "periodo": ["type": "string", "enum": ["", "esteMes", "mesPassado", "mes"]],
                "mes": ["type": "string", "description": "AAAA-MM quando periodo é 'mes'; senão vazio."],
                "valor": ["type": "string", "description": "Só dígitos e ponto decimal; vazio se não houver."],
                "subscricao": ["type": "string", "description": "O nome da subscrição a cancelar; vazio se não houver."],
            ],
            "required": ["intencao", "periodo", "mes", "valor", "subscricao"],
            "additionalProperties": false,
        ]
        let json = try await PedidoAoClaude.json(
            chave: chave, modelo: modelo, esquema: esquema,
            sistema: PedidoDeIntencao.instrucoes(subscricoes: subscricoes, hoje: hoje), texto: texto
        )
        return try Self.ler(Data(json.utf8), texto: texto, subscricoes: subscricoes)
    }

    static func ler(_ dados: Data, texto: String, subscricoes: [String]) throws -> IntencaoDaLumi {
        let c = try JSONDecoder().decode(Classificacao.self, from: dados)
        guard let intencao = PedidoDeIntencao.intencao(
            intencao: c.intencao, periodo: c.periodo, mes: c.mes, valor: c.valor,
            subscricao: c.subscricao, texto: texto, subscricoes: subscricoes
        ) else { throw ErroDaLumi.semResposta("Intenção desconhecida: \(c.intencao)") }
        return intencao
    }
}

/// Um pedido à API da Anthropic com resposta em JSON garantido (structured outputs).
nonisolated enum PedidoAoClaude {
    private struct Envelope: Decodable {
        struct Bloco: Decodable {
            let type: String
            let text: String?
        }

        let content: [Bloco]
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case content
            case stopReason = "stop_reason"
        }
    }

    static func json(chave: String, modelo: String, esquema: [String: Any], sistema: String, texto: String, maxTokens: Int = 512, esforco: String = "low", espera: TimeInterval = 30) async throws -> String {
        let corpo: [String: Any] = [
            "model": modelo,
            "max_tokens": maxTokens,
            "output_config": ["effort": esforco, "format": ["type": "json_schema", "schema": esquema]],
            // Se o Claude recusar por precaução, a API tenta outro modelo sozinha.
            "fallbacks": "default",
            "system": sistema,
            "messages": [["role": "user", "content": texto]],
        ]
        var pedido = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        pedido.httpMethod = "POST"
        pedido.timeoutInterval = espera
        pedido.setValue("application/json", forHTTPHeaderField: "content-type")
        pedido.setValue(chave, forHTTPHeaderField: "x-api-key")
        pedido.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        pedido.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        pedido.httpBody = try JSONSerialization.data(withJSONObject: corpo)

        let (dados, resposta) = try await URLSession.shared.data(for: pedido)
        guard (resposta as? HTTPURLResponse)?.statusCode == 200 else {
            throw ErroDaLumi.semResposta("HTTP \((resposta as? HTTPURLResponse)?.statusCode ?? 0)")
        }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: dados),
              envelope.stopReason != "refusal",
              let json = envelope.content.first(where: { $0.type == "text" })?.text else {
            throw ErroDaLumi.semResposta("Resposta inesperada do Claude")
        }
        return json
    }
}

// MARK: - No iPhone (Apple Intelligence)

@Generable(description: "A intenção de um pedido feito à assistente de finanças")
nonisolated struct IntencaoGerada {
    @Guide(description: "Uma de: gastos, poupar, subscricoes, cancelar, repartir, organizarMes, documentos, perguntaLivre, ola, foraDoAmbito.")
    var intencao: String
    @Guide(description: "Para gastos: esteMes, mesPassado ou mes. Vazio nos outros casos.")
    var periodo: String
    @Guide(description: "AAAA-MM quando periodo é mes; senão vazio.")
    var mes: String
    @Guide(description: "O valor recebido, só dígitos e ponto decimal; vazio se não houver.")
    var valor: String
    @Guide(description: "O nome da subscrição a cancelar; vazio se não houver.")
    var subscricao: String
}

nonisolated struct ClassificadorNoDispositivo: ClassificadorDaLumi {
    func classificar(_ texto: String, subscricoes: [String], hoje: Date) async throws -> IntencaoDaLumi {
        let sessao = LanguageModelSession(instructions: PedidoDeIntencao.instrucoes(subscricoes: subscricoes, hoje: hoje))
        let g = try await sessao.respond(to: texto, generating: IntencaoGerada.self).content
        guard let intencao = PedidoDeIntencao.intencao(
            intencao: g.intencao, periodo: g.periodo, mes: g.mes, valor: g.valor,
            subscricao: g.subscricao, texto: texto, subscricoes: subscricoes
        ) else { throw ErroDaLumi.semResposta("Intenção desconhecida") }
        return intencao
    }
}

// MARK: - Recurso

/// Claude quando há chave, o modelo do iPhone quando existe, e as regras
/// sempre no fim: a Lumi percebe sempre alguma coisa.
nonisolated struct ClassificadorComRecurso: ClassificadorDaLumi {
    let cadeia: [any ClassificadorDaLumi]

    func classificar(_ texto: String, subscricoes: [String], hoje: Date) async throws -> IntencaoDaLumi {
        for classificador in cadeia {
            if let intencao = try? await classificador.classificar(texto, subscricoes: subscricoes, hoje: hoje) {
                return intencao
            }
        }
        return ClassificadorPorRegras.classificar(texto, subscricoes: subscricoes, hoje: hoje)
    }

    static func padrao() -> ClassificadorComRecurso {
        var cadeia: [any ClassificadorDaLumi] = []
        if let chave = CofreDeChaves.ler(CofreDeChaves.contaClaude), !chave.isEmpty {
            cadeia.append(ClassificadorClaude(chave: chave))
        }
        if case .available = SystemLanguageModel.default.availability {
            cadeia.append(ClassificadorNoDispositivo())
        }
        cadeia.append(ClassificadorPorRegras())
        return ClassificadorComRecurso(cadeia: cadeia)
    }
}

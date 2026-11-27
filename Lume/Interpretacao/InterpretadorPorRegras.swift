import Foundation
import RegexBuilder

/// Alternativa determinística ao modelo de linguagem: regex e heurísticas.
/// Garante que o registo por texto funciona sempre — no simulador,
/// sem Apple Intelligence, ou se o modelo falhar.
nonisolated struct InterpretadorPorRegras: InterpretadorDeDespesas {

    func interpretar(_ frase: String, categorias: [String], hoje: Date) async throws -> PropostaDeTransacao {
        // "jantar 12/11 25": a data escrita sai da frase antes de tudo o
        // resto, para o 12 não ser lido como valor nem ficar na descrição.
        let dataEscrita = Self.extrairDataEscrita(de: frase) ?? Self.extrairDataPorExtenso(de: frase)
        let texto = dataEscrita?.restoDaFrase ?? frase
        let minusculas = texto.lowercased()

        guard let valor = Self.extrairValor(de: minusculas) else {
            throw ErroDeInterpretacao.textoSemValor
        }

        let tipo: TipoTransacao = Self.palavrasDeReceita.contains(where: minusculas.contains)
            ? .receita
            : .despesa

        // "anteontem" primeiro, porque contém "ontem" (o mesmo em inglês).
        let palavrasDeData = [
            ("anteontem", "anteontem"), ("day before yesterday", "anteontem"),
            ("ontem", "ontem"), ("yesterday", "ontem"),
        ]
        let diaDaSemana = Self.extrairDiaDaSemana(de: minusculas)
        let palavraDeData = dataEscrita?.data
            ?? palavrasDeData.first { minusculas.contains($0.0) }?.1
            ?? diaDaSemana
            ?? Self.extrairDiaDoMes(de: minusculas)
            ?? "hoje"
        let data = ResolutorDeDatas.resolver(palavraDeData, emRelacaoA: hoje)

        // "dia 3" sai da descrição; o número já não é o valor.
        let semDiaDoMes = texto.replacing(/(?i)\b(?:dia|day)\s+\d{1,2}\b/, with: "")

        return PropostaDeTransacao(
            valor: valor,
            tipo: tipo,
            descricao: Self.extrairDescricao(de: semDiaDoMes, tipo: tipo, semAPalavra: diaDaSemana),
            loja: Self.extrairLoja(de: minusculas),
            nomeDaCategoria: Self.extrairCategoria(de: minusculas, entre: categorias),
            data: data
        )
    }

    // MARK: - Data

    /// "12/11" ou "12/11/2025", como se escreve em Portugal. Devolve a data
    /// tal como foi escrita (para o resolutor) e a frase sem ela. Uma fração
    /// de uma medida ("1/2 kg de queijo") não é uma data.
    private static func extrairDataEscrita(de frase: String) -> (data: String, restoDaFrase: String)? {
        let padrao = /(\d{1,2})\/(\d{1,2})(?:\/(\d{4}))?(?![\d\/])(?!\s*(?i:kg|kilos?|quilos?|g|l|litros?|doses?|horas?|h)\b)/
        for correspondencia in frase.matches(of: padrao) {
            // Colada a outro número ("12,3/4", "2025/3/4") não é uma data.
            if correspondencia.range.lowerBound > frase.startIndex,
               let anterior = frase[..<correspondencia.range.lowerBound].last,
               anterior.isNumber || ".,/".contains(anterior) { continue }
            guard let dia = Int(correspondencia.1), (1...31).contains(dia),
                  let mes = Int(correspondencia.2), (1...12).contains(mes) else { continue }
            var resto = frase
            resto.replaceSubrange(correspondencia.range, with: " ")
            return (String(correspondencia.0), resto)
        }
        return nil
    }

    private static let meses: [String: Int] = [
        "janeiro": 1, "fevereiro": 2, "março": 3, "marco": 3, "abril": 4, "maio": 5, "junho": 6,
        "julho": 7, "agosto": 8, "setembro": 9, "outubro": 10, "novembro": 11, "dezembro": 12,
        "january": 1, "february": 2, "march": 3, "april": 4, "may": 5, "june": 6,
        "july": 7, "august": 8, "september": 9, "october": 10, "november": 11, "december": 12,
    ]

    /// "há 3 dias", "3 days ago", "3 de março", "March 3": a data dita por
    /// palavras sai da frase, para o 3 não ser lido como valor. Devolve o
    /// texto que o resolutor percebe ("há 3 dias", "3/3", "3/3/2025").
    private static func extrairDataPorExtenso(de frase: String) -> (data: String, restoDaFrase: String)? {
        func sem(_ intervalo: Range<String.Index>) -> String {
            var resto = frase
            resto.replaceSubrange(intervalo, with: " ")
            return resto
        }
        if let ha = frase.firstMatch(of: /(?i)\bh[áa]\s+(\d{1,3})\s+dias?\b|\b(\d{1,3})\s+days?\s+ago\b/),
           let dias = (ha.1 ?? ha.2).map(String.init) {
            return ("há \(dias) dias", sem(ha.range))
        }
        let nomes = "janeiro|fevereiro|março|marco|abril|maio|junho|julho|agosto|setembro|outubro|novembro|dezembro|january|february|march|april|may|june|july|august|september|october|november|december"
        // "3 de março [de 2025]", "3 march"
        let diaPrimeiro = try! Regex("(?i)\\b(\\d{1,2})\\s+(?:de\\s+)?(\(nomes))\\b(?:\\s+(?:de\\s+)?(\\d{4})\\b)?")
        // "march 3 [2025]"
        let mesPrimeiro = try! Regex("(?i)\\b(\(nomes))\\s+(\\d{1,2})\\b(?:,?\\s+(\\d{4})\\b)?")
        for (padrao, diaNoGrupo) in [(diaPrimeiro, 1), (mesPrimeiro, 2)] {
            guard let m = frase.firstMatch(of: padrao),
                  let dia = m.output[diaNoGrupo].substring.flatMap({ Int($0) }), (1...31).contains(dia),
                  let mes = m.output[3 - diaNoGrupo].substring.flatMap({ meses[$0.lowercased()] })
            else { continue }
            let ano = m.output[3].substring.map { "/\($0)" } ?? ""
            return ("\(dia)/\(mes)\(ano)", sem(m.range))
        }
        return nil
    }

    /// "jantar sexta 20", "no sábado", "last friday". Os nomes curtos
    /// ("segunda", "quinta") não contam quando fazem parte de outra coisa:
    /// "segunda mão", "quinta do lago".
    private static func extrairDiaDaSemana(de texto: String) -> String? {
        let palavras = texto
            .split(whereSeparator: { !$0.isLetter && $0 != "-" })
            .map(String.init)
        for (indice, palavra) in palavras.enumerated() where ResolutorDeDatas.diaDaSemana(palavra) != nil {
            let seguinte = indice + 1 < palavras.count ? palavras[indice + 1] : ""
            if !palavra.contains("-"), Self.palavrasQueAnulamODia.contains(seguinte) { continue }
            return palavra
        }
        return nil
    }

    private static let palavrasQueAnulamODia: Set<String> = ["mão", "mao", "do", "da", "dos", "das"]

    /// "dia 3" → "dia 3", para o resolutor escolher o dia 3 mais recente.
    private static func extrairDiaDoMes(de texto: String) -> String? {
        texto.firstMatch(of: /\b(?:dia|day)\s+(\d{1,2})\b/).map { "dia \($0.1)" }
    }

    // MARK: - Valor

    /// Lê o valor da frase. Por ordem: "12 euros e 50 cêntimos" (como se
    /// diz em voz alta), "80 cêntimos", o número colado ao "€" ou a "euros"
    /// (para "2 cafés 3,20€" dar 3,20) e, sem símbolo, o primeiro número que
    /// não seja um dia ("dia 3") nem uma fração. Aceita milhares à
    /// portuguesa ("1.200", "1.234,56") e "3€50".
    private static func extrairValor(de texto: String) -> Decimal? {
        // "12 euros e 50 cêntimos", "12 euros e 50": os euros e os cêntimos
        // somam-se. Sem a palavra "cêntimos" só contam dois dígitos, para
        // "20 euros e 3 cafés" continuar a dar 20.
        let eurosECentimos = /(\d{1,3}(?:\.\d{3})+|\d+)\s*(?:€|euros?|eur)\s+(?:e|and)\s+(?:(\d{1,2})\s*c(?:[êe]ntimos?|ents?)\b|(\d{2})(?![\d.,€]|\s*(?:€|eur)))/
        if let partes = texto.firstMatch(of: eurosECentimos),
           let euros = decimal(de: String(partes.1)),
           let centimos = (partes.2 ?? partes.3).flatMap({ Int($0) }) {
            return euros + Decimal(centimos) / 100
        }
        // "80 cêntimos" antes do caso geral, senão o 80 seria lido como euros.
        // "20 centímetros" não são cêntimos.
        if let centimos = texto.firstMatch(of: /(\d+)\s*c(?:[êe]ntimos?|ents?)\b/),
           let inteiro = Int(centimos.1) {
            return Decimal(inteiro) / 100
        }
        // "3€50" — euros e cêntimos à volta do símbolo.
        if let partido = texto.firstMatch(of: /(\d+)€(\d{2})(?!\d)/),
           let euros = Decimal(string: String(partido.1)),
           let centimos = Decimal(string: String(partido.2)) {
            return euros + centimos / 100
        }
        let numero = /\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:[.,]\d{1,2})?/
        let comSimbolo = Regex {
            Capture { numero }
            ZeroOrMore(.whitespace)
            ChoiceOf { "€"; "eur" }
        }
        if let junto = texto.firstMatch(of: comSimbolo) {
            return decimal(de: String(junto.1))
        }
        if let antes = texto.firstMatch(of: Regex { "€"; ZeroOrMore(.whitespace); Capture { numero } }) {
            return decimal(de: String(antes.1))
        }
        for candidato in texto.matches(of: numero) {
            let anterior = texto[..<candidato.range.lowerBound].split(separator: " ").last
            if anterior == "dia" || anterior == "day" { continue }
            // "1/2 kg de queijo 4,50": uma fração não é o valor.
            if texto[candidato.range.upperBound...].first == "/"
                || texto[..<candidato.range.lowerBound].last == "/" { continue }
            return decimal(de: String(candidato.0))
        }
        return nil
    }

    /// "1.234,56" → 1234.56; "12.50" → 12.5; "1.200" e "1,200" → 1200. Um
    /// separador só é de milhares quando é seguido de exatamente três dígitos
    /// (nenhum valor em euros tem três casas decimais).
    private static func decimal(de numero: String) -> Decimal? {
        var limpo = numero
        if limpo.firstMatch(of: /^\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?$/) != nil {
            limpo = limpo.replacingOccurrences(of: ".", with: "")
        } else if limpo.firstMatch(of: /^\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?$/) != nil {
            limpo = limpo.replacingOccurrences(of: ",", with: "")
        }
        limpo = limpo.replacingOccurrences(of: ",", with: ".")
        return Decimal(string: limpo, locale: Locale(identifier: "en_US_POSIX"))
    }

    // MARK: - Heurísticas de texto

    private static let palavrasDeReceita = [
        "recebi", "salário", "salario", "ordenado", "reembolso", "prémio", "premio",
        // Inglês
        "received", "salary", "paycheck", "refund", "bonus", "income", "got paid",
    ]

    private static let palavrasIgnoradas: Set<String> = [
        "gastei", "paguei", "comprei", "recebi", "dei", "foi", "foram",
        "hoje", "ontem", "anteontem",
        "€", "eur", "euro", "euros", "cêntimo", "centimo", "cêntimos", "centimos", "cent", "cents",
        "no", "na", "nos", "nas", "em", "de", "do", "da", "o", "a", "os", "as",
        "um", "uma", "por", "com", "e", "para",
        // Inglês
        "spent", "paid", "bought", "got", "received", "my", "on", "at", "for", "the", "an",
        "in", "of", "with", "and", "to", "today", "yesterday", "day", "before", "last",
    ]

    /// `semAPalavra` é o dia da semana lido como data ("sexta"), que sai da
    /// descrição — só esse, para "roupa em segunda mão" ficar inteira.
    private static func extrairDescricao(de texto: String, tipo: TipoTransacao, semAPalavra dataLida: String? = nil) -> String {
        let palavras = texto
            .split(separator: " ")
            .map(String.init)
            .filter { palavra in
                let limpa = palavra.lowercased().trimmingCharacters(in: .punctuationCharacters)
                let ehNumero = limpa.firstMatch(of: /^€?\d[\d.,]*€?\d*$/) != nil
                return !ehNumero && !palavrasIgnoradas.contains(limpa) && limpa != dataLida && !limpa.isEmpty
            }

        guard !palavras.isEmpty else {
            return tipo == .receita ? "Receita" : "Despesa"
        }
        return palavras.joined(separator: " ").capitalizarPrimeiraLetra()
    }

    /// Palavras-chave curtas que colidem com outras palavras comuns.
    private static let soPalavraInteira: Set<String> = ["passe", "metro"]

    private static let lojasConhecidas = [
        "pingo doce": "Pingo Doce", "continente": "Continente", "lidl": "Lidl",
        "aldi": "Aldi", "auchan": "Auchan", "intermarché": "Intermarché",
        "mercadona": "Mercadona", "galp": "Galp", "bp": "BP", "prio": "Prio",
        "ikea": "IKEA", "fnac": "FNAC", "worten": "Worten", "zara": "Zara",
        "uber eats": "Uber Eats", "uber": "Uber", "bolt": "Bolt", "glovo": "Glovo",
    ]

    private static func extrairLoja(de texto: String) -> String? {
        // "uber eats" está antes de "uber" para o nome mais específico ganhar.
        lojasConhecidas.sorted { $0.key.count > $1.key.count }
            .first { comecaPalavra($0.key, em: texto) }?
            .value
    }

    /// A palavra-chave conta quando começa uma palavra do texto: "livro"
    /// apanha "livros", mas "renda" não apanha "prenda" nem "prio" apanha
    /// "próprio". As de `soPalavraInteira` também não podem continuar:
    /// "passe" não apanha "passeio" nem "metro" apanha "metros" (de medida).
    private static func comecaPalavra(_ chave: String, em texto: String) -> Bool {
        var procura = texto.startIndex..<texto.endIndex
        while let encontrada = texto.range(of: chave, range: procura) {
            let inicioOk = encontrada.lowerBound == texto.startIndex
                || !texto[texto.index(before: encontrada.lowerBound)].isLetter
            let fimOk = !soPalavraInteira.contains(chave)
                || encontrada.upperBound == texto.endIndex
                || !texto[encontrada.upperBound].isLetter
            if inicioOk && fimOk { return true }
            procura = texto.index(after: encontrada.lowerBound)..<texto.endIndex
        }
        return false
    }

    /// Palavras-chave → nome canónico de categoria. Só é devolvido um nome
    /// que exista mesmo na lista de categorias do utilizador.
    private static let palavrasPorCategoria: [(palavras: [String], categoria: String)] = [
        (["almoço", "almoco", "jantar", "café", "cafe", "bica", "galão", "pastel", "pequeno-almoço", "lanche",
          "restaurante", "pastelaria", "padaria", "pizza", "sushi", "hambúrguer", "hamburguer", "mcdonald",
          "burger", "hamburger", "kfc", "cerveja", "time out", "uber eats", "glovo", "bolt food",
          "lunch", "dinner", "breakfast", "brunch", "coffee", "restaurant", "bakery", "beer", "takeaway"], "Restauração"),
        (["pingo doce", "continente", "lidl", "aldi", "auchan", "intermarché", "intermarche", "mercadona",
          "minipreço", "supermercado", "hipermercado", "mercearia", "mercado", "frutaria", "talho", "compras",
          "groceries", "grocery", "supermarket"], "Supermercado"),
        (["uber", "bolt", "táxi", "taxi", "gasolina", "gasóleo", "combustível", "galp", "repsol",
          "passe", "navegante", "metro", "comboio", "autocarro", "carris", "portagem", "via verde",
          "estacionamento", "parque", "fuel", "petrol", "parking", "train", "subway", "toll"], "Transportes"),
        (["renda", "edp", "água", "luz", "gás", "condomínio", "internet", "meo", "vodafone", "nos ",
          "ikea", "leroy", "limpeza", "rent", "electricity", "utilities"], "Casa"),
        (["netflix", "spotify", "hbo", "disney", "icloud", "prime video", "youtube premium",
          "chatgpt", "subscrição", "assinatura", "mensalidade", "subscription"], "Subscrições"),
        (["farmácia", "farmacia", "parafarmácia", "parafarmacia", "médico", "medico", "dentista", "consulta", "hospital", "clínica",
          "clinica", "análises", "óculos", "ginásio", "ginasio", "pharmacy", "doctor", "dentist", "gym"], "Saúde"),
        (["cinema", "concerto", "bilhete", "livro", "teatro", "museu", "festival", "jogo", "videojogo", "steam",
          "playstation", "fnac", "movie", "concert", "museum"], "Lazer"),
        (["roupa", "zara", "h&m", "primark", "bershka", "mango", "sapatos", "ténis", "tenis",
          "calças", "camisola", "casaco", "vestido", "clothes", "shoes", "jacket", "dress"], "Roupa"),
    ]

    /// Sugere uma categoria para um texto livre (frase, loja ou descrição),
    /// só por palavras-chave. Usado também como recurso quando o modelo de
    /// linguagem não escolhe categoria, e para os talões.
    static func sugerirCategoria(para texto: String, entre categorias: [String]) -> String? {
        extrairCategoria(de: texto.lowercased(), entre: categorias)
    }

    private static func extrairCategoria(de texto: String, entre categorias: [String]) -> String? {
        // O nome exato de uma categoria do utilizador tem prioridade sobre as
        // heurísticas, mas só como palavra inteira: "casaco" não é "Casa".
        let palavras = " " + String(texto.map { $0.isLetter ? $0 : " " }) + " "
        if let direta = categorias.first(where: { palavras.contains(" \($0.lowercased()) ") }) {
            return direta
        }
        // Se a categoria da primeira palavra-chave não existir na lista do
        // utilizador, continua-se à procura nas seguintes.
        for (palavras, categoria) in palavrasPorCategoria
        where palavras.contains(where: { comecaPalavra($0, em: texto) }) {
            if let existente = categorias.first(where: {
                $0.compare(categoria, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            }) {
                return existente
            }
        }
        return nil
    }
}

nonisolated private extension String {
    func capitalizarPrimeiraLetra() -> String {
        guard let primeira = first else { return self }
        return primeira.uppercased() + dropFirst()
    }
}

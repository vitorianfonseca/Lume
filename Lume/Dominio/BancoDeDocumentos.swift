import Foundation

/// Os tipos de documento do banco de documentos.
nonisolated enum TipoDeDocumento: String, Codable, CaseIterable, Identifiable, Sendable {
    case fatura, recibo, contrato, extrato, irs, seguro, garantia, saude, salario, outro

    var id: String { rawValue }

    var nome: String {
        switch self {
        case .fatura: String(localized: "Fatura")
        case .recibo: String(localized: "Recibo")
        case .contrato: String(localized: "Contrato")
        case .extrato: String(localized: "Extrato")
        case .irs: String(localized: "IRS")
        case .seguro: String(localized: "Seguro")
        case .garantia: String(localized: "Garantia")
        case .saude: String(localized: "Saúde")
        case .salario: String(localized: "Recibo de vencimento")
        case .outro: String(localized: "Outro")
        }
    }

    var plural: String {
        switch self {
        case .fatura: String(localized: "Faturas")
        case .recibo: String(localized: "Recibos")
        case .contrato: String(localized: "Contratos")
        case .extrato: String(localized: "Extratos")
        case .irs: String(localized: "IRS")
        case .seguro: String(localized: "Seguros")
        case .garantia: String(localized: "Garantias")
        case .saude: String(localized: "Saúde")
        case .salario: String(localized: "Vencimentos")
        case .outro: String(localized: "Outros")
        }
    }

    var simbolo: String {
        switch self {
        case .fatura: "doc.text"
        case .recibo: "receipt"
        case .contrato: "signature"
        case .extrato: "building.columns"
        case .irs: "percent"
        case .seguro: "shield.lefthalf.filled"
        case .garantia: "checkmark.seal"
        case .saude: "cross.case"
        case .salario: "banknote"
        case .outro: "doc"
        }
    }

    /// Palavras (normalizadas) que denunciam o tipo num documento lido, do
    /// mais específico para o mais geral: o primeiro que aparecer ganha.
    fileprivate static let pistasNoDocumento: [(TipoDeDocumento, [String])] = [
        (.salario, ["recibo de vencimento", "vencimento base", "salario", "payslip"]),
        (.irs, ["irs", "modelo 3", "nota de liquidacao", "autoridade tributaria", "declaracao de rendimentos"]),
        (.seguro, ["apolice", "seguradora", "seguro", "insurance policy"]),
        (.contrato, ["contrato", "clausula", "agreement"]),
        (.garantia, ["garantia", "warranty"]),
        (.extrato, ["extrato", "iban", "saldo disponivel", "bank statement"]),
        (.saude, ["consulta", "receita medica", "farmacia", "hospital", "clinica", "dentari"]),
        (.fatura, ["fatura", "factura", "invoice"]),
        (.recibo, ["recibo", "talao", "receipt", "comprovativo"]),
    ]

    /// Raízes (normalizadas) com que se pede este tipo: "faturas", "o contrato"…
    fileprivate var raizesNoPedido: [String] {
        switch self {
        case .fatura: ["fatur", "factur", "invoice"]
        case .recibo: ["recibo", "talao", "taloes", "receipt", "comprovativ"]
        case .contrato: ["contrat", "contract"]
        case .extrato: ["extrato", "statement"]
        case .irs: ["irs"]
        case .seguro: ["seguro", "apolice", "insurance"]
        case .garantia: ["garantia", "warrant"]
        case .saude: ["saude", "medic", "consulta", "health"]
        case .salario: ["vencimento", "salario", "payslip"]
        case .outro: []
        }
    }
}

/// O que se guarda de cada documento para o encontrar (sem o PDF), e o que
/// vai nos cartões da Lumi.
nonisolated struct FichaDeDocumento: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    var titulo: String
    var tipo: TipoDeDocumento
    var entidade: String
    var data: Date?
    var valor: Decimal?
    /// O texto lido do documento — só para procurar; vazio nos cartões.
    var texto: String = ""
}

// MARK: - Ler um documento

/// O que se percebe de um documento pelo texto lido (OCR): o tipo, quem o
/// emitiu, a data e o total. Só regras — funciona sem rede nem modelo, e a
/// pessoa revê tudo antes de guardar.
nonisolated enum LeitorDeDocumentos {
    struct Leitura: Equatable, Sendable {
        var tipo: TipoDeDocumento
        var entidade: String?
        var data: Date?
        var valor: Decimal?

        /// "Fatura EDP · março de 2025".
        func titulo(calendario: Calendar = .current, local: Locale = .current) -> String {
            var partes = [tipo.nome]
            if let entidade, !entidade.isEmpty { partes.append(entidade) }
            var titulo = partes.joined(separator: " ")
            if let data {
                let formato = DateFormatter()
                formato.calendar = calendario
                formato.timeZone = calendario.timeZone
                formato.locale = local
                formato.setLocalizedDateFormatFromTemplate("LLLLyyyy")
                titulo += " · " + formato.string(from: data)
            }
            return titulo
        }
    }

    /// Quem costuma emitir documentos em Portugal. `exato`: só conta escrito
    /// em maiúsculas ("NOS" é uma operadora; "nos" é uma palavra).
    private static let entidades: [(nome: String, pistas: [String], exato: Bool)] = [
        ("EDP", ["edp"], false), ("Galp", ["galp"], false), ("Endesa", ["endesa"], false),
        ("Goldenergy", ["goldenergy"], false), ("Iberdrola", ["iberdrola"], false),
        ("MEO", ["meo"], false), ("NOS", ["NOS"], true), ("Vodafone", ["vodafone"], false), ("DIGI", ["digi"], false),
        ("EPAL", ["epal"], false), ("CGD", ["caixa geral de depositos", "cgd"], false),
        ("Millennium", ["millennium"], false), ("BPI", ["bpi"], false), ("Santander", ["santander"], false),
        ("Novo Banco", ["novo banco", "novobanco"], false), ("ActivoBank", ["activobank"], false),
        ("Revolut", ["revolut"], false), ("Fidelidade", ["fidelidade"], false), ("Allianz", ["allianz"], false),
        ("Ageas", ["ageas"], false), ("Tranquilidade", ["tranquilidade"], false), ("Generali", ["generali"], false),
        ("Zurich", ["zurich"], false), ("Finanças", ["autoridade tributaria", "financas"], false),
        ("Segurança Social", ["seguranca social"], false), ("Continente", ["continente"], false),
        ("Pingo Doce", ["pingo doce"], false), ("Lidl", ["lidl"], false), ("Auchan", ["auchan"], false),
        ("Worten", ["worten"], false), ("Fnac", ["fnac"], false), ("IKEA", ["ikea"], false),
        ("Apple", ["apple"], false), ("Amazon", ["amazon"], false), ("CUF", ["cuf"], false),
        ("Lusíadas", ["lusiadas"], false), ("Luz Saúde", ["luz saude"], false), ("Via Verde", ["via verde"], false),
        ("Netflix", ["netflix"], false), ("Spotify", ["spotify"], false), ("Uber", ["uber"], false), ("Bolt", ["bolt"], false),
    ]

    static func ler(_ texto: String, hoje: Date = .now, calendario: Calendar = .current) -> Leitura {
        let normal = normalizar(texto)
        let tipo = TipoDeDocumento.pistasNoDocumento.first { _, pistas in pistas.contains { normal.contains($0) } }?.0 ?? .outro
        return Leitura(
            tipo: tipo,
            entidade: entidade(texto, normal: normal),
            data: data(normal, hoje: hoje, calendario: calendario),
            valor: total(normal)
        )
    }

    private static func entidade(_ texto: String, normal: String) -> String? {
        for e in entidades {
            let onde = e.exato ? texto : normal
            if e.pistas.contains(where: { onde.range(of: "\\b\(NSRegularExpression.escapedPattern(for: $0))\\b", options: .regularExpression) != nil }) {
                return e.nome
            }
        }
        // A primeira linha com cara de nome: curta, quase só letras.
        for linha in texto.split(whereSeparator: \.isNewline).prefix(4) {
            let l = linha.trimmingCharacters(in: .whitespaces)
            let letras = l.filter(\.isLetter).count
            guard (3...40).contains(l.count), letras >= 3, Double(letras) / Double(l.count) > 0.7 else { continue }
            return l
        }
        return nil
    }

    private static let meses = ["janeiro", "fevereiro", "marco", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]

    /// A primeira data válida, não mais do que um ano no futuro (prazos de
    /// validade, como "válido até 2040", não são a data do documento).
    private static func data(_ normal: String, hoje: Date, calendario: Calendar) -> Date? {
        var candidatas: [(posicao: Int, data: Date)] = []
        func juntar(_ padrao: String, _ fazer: ([String]) -> (Int, Int, Int)?) {
            guard let regex = try? NSRegularExpression(pattern: padrao) else { return }
            let ns = normal as NSString
            for m in regex.matches(in: normal, range: NSRange(location: 0, length: ns.length)) {
                let grupos = (1..<m.numberOfRanges).map { ns.substring(with: m.range(at: $0)) }
                guard let (a, me, d) = fazer(grupos) else { continue }
                var c = DateComponents(); c.year = a; c.month = me; c.day = d
                guard let data = calendario.date(from: c),
                      calendario.component(.day, from: data) == d, calendario.component(.month, from: data) == me,
                      a >= 1990,
                      data <= calendario.date(byAdding: .year, value: 1, to: hoje) ?? hoje
                else { continue }
                candidatas.append((m.range.location, data))
            }
        }
        juntar(#"\b(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})\b"#) { g in (Int(g[2])!, Int(g[1])!, Int(g[0])!) }
        juntar(#"\b(\d{4})-(\d{2})-(\d{2})\b"#) { g in (Int(g[0])!, Int(g[1])!, Int(g[2])!) }
        juntar(#"\b(\d{1,2}) de (\#(meses.joined(separator: "|"))) de (\d{4})\b"#) { g in
            guard let mes = meses.firstIndex(of: g[1]) else { return nil }
            return (Int(g[2])!, mes + 1, Int(g[0])!)
        }
        return candidatas.min { $0.posicao < $1.posicao }?.data
    }

    /// O valor depois de "total" (o último "total a pagar", se houver).
    private static func total(_ normal: String) -> Decimal? {
        let linhas = normal.split(whereSeparator: \.isNewline).map(String.init)
        let comTotal = linhas.filter { $0.contains("total") }
        guard let linha = comTotal.last(where: { $0.contains("a pagar") }) ?? comTotal.last,
              let inicio = linha.range(of: "total") else { return nil }
        // As percentagens (IVA 23%) não são o total.
        let resto = String(linha[inicio.upperBound...]).replacingOccurrences(of: #"\d+\s?%"#, with: "", options: .regularExpression)
        return ClassificadorPorRegras.valorNoTexto(resto)
    }

    static func normalizar(_ texto: String) -> String {
        ClassificadorPorRegras.normalizar(texto).lowercased()
    }
}

// MARK: - Procurar

/// Encontrar documentos pelo que se pede em linguagem normal: "a fatura da
/// EDP de março", "o contrato da casa", "as minhas faturas".
nonisolated enum PesquisaDeDocumentos {
    private static let palavrasVazias: Set<String> = [
        "a", "o", "as", "os", "um", "uma", "de", "da", "do", "das", "dos", "e", "em", "na", "no", "nas", "nos",
        "para", "por", "com", "me", "minha", "meu", "minhas", "meus", "onde", "esta", "estao", "qual", "quais",
        "encontra", "encontrar", "procura", "procurar", "mostra", "mostrar", "abre", "abrir", "busca", "buscar",
        "vai", "ir", "quero", "preciso", "ver", "documento", "documentos", "papel", "papeis", "digitalizado", "digitalizados",
        "find", "show", "open", "my", "the", "of", "from", "for", "document", "documents", "where", "is", "please", "lumi",
    ]

    /// "Os meus documentos": não diz o quê, por isso mostram-se os recentes.
    static func ePedidoGeral(_ pedido: String) -> Bool {
        let palavras = LeitorDeDocumentos.normalizar(pedido).split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return !palavras.isEmpty && palavras.allSatisfy { palavrasVazias.contains($0) }
    }

    static func procurar(
        _ pedido: String, em fichas: [FichaDeDocumento], hoje: Date = .now, calendario: Calendar = .current
    ) -> [FichaDeDocumento] {
        let palavras = LeitorDeDocumentos.normalizar(pedido)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)

        let tipo = TipoDeDocumento.allCases.first { t in palavras.contains { p in t.raizesNoPedido.contains { p.hasPrefix($0) } } }
        let mes = ClassificadorPorRegras.meses.first { m in m.1.contains { palavras.contains($0) } }?.0
        let ano = palavras.compactMap { Int($0) }.first { (1990...2100).contains($0) }

        let termos = palavras.filter { p in
            !palavrasVazias.contains(p)
                && !(tipo?.raizesNoPedido.contains { p.hasPrefix($0) } ?? false)
                && !ClassificadorPorRegras.meses.contains { $0.1.contains(p) }
                && Int(p) == nil
                && p.count > 1
        }

        func palavrasDe(_ texto: String) -> [String] {
            LeitorDeDocumentos.normalizar(texto).split { !$0.isLetter && !$0.isNumber }.map(String.init)
        }
        func casa(_ termo: String, _ alvo: [String]) -> Bool {
            alvo.contains { $0 == termo || (termo.count >= 4 && ($0.hasPrefix(termo) || termo.hasPrefix($0) && $0.count >= 4)) }
        }

        var resultado: [(ficha: FichaDeDocumento, pontos: Int)] = []
        for ficha in fichas {
            // O mês e o ano pedidos são filtros: "de março" exclui abril.
            if let data = ficha.data {
                if let mes, calendario.component(.month, from: data) != mes { continue }
                if let ano, calendario.component(.year, from: data) != ano { continue }
            } else if mes != nil || ano != nil {
                continue
            }

            var pontos = 0
            if !termos.isEmpty {
                let nome = palavrasDe(ficha.titulo + " " + ficha.entidade)
                let texto = palavrasDe(ficha.texto)
                let nosTermos = termos.reduce(0) { soma, termo in
                    soma + (casa(termo, nome) ? 4 : (casa(termo, texto) ? 1 : 0))
                }
                guard nosTermos > 0 else { continue }
                pontos += nosTermos
                if let tipo { pontos += ficha.tipo == tipo ? 3 : -2 }
            } else if let tipo {
                guard ficha.tipo == tipo else { continue }
                pontos += 3
            } else if mes != nil || ano != nil {
                pontos += 1
            } else {
                continue
            }
            resultado.append((ficha, pontos))
        }
        return resultado
            .sorted { ($0.pontos, $0.ficha.data ?? .distantPast) > ($1.pontos, $1.ficha.data ?? .distantPast) }
            .map(\.ficha)
    }
}

import Foundation

/// Lê o extrato que os bancos deixam descarregar em CSV (CGD, Millennium,
/// Santander, Novo Banco, Revolut, …) e devolve os movimentos. Cada banco
/// tem o seu formato, por isso nada é fixo: descobre-se o separador, a
/// linha do cabeçalho e as colunas de data, descrição e valor (ou débito e
/// crédito) pelos nomes, e os números e as datas em qualquer das formas
/// habituais. Tudo corre no iPhone; o ficheiro não sai dele.
nonisolated enum ImportadorDeExtratos {
    struct Linha: Equatable, Sendable {
        var data: Date
        var descricao: String
        /// Sempre positivo; o sinal está no tipo.
        var valor: Decimal
        var tipo: TipoTransacao
    }

    enum Erro: Error, Equatable {
        /// Não há uma linha com data e valor que sirva de cabeçalho.
        case formatoDesconhecido
        /// O cabeçalho está lá, mas nenhuma linha se leu.
        case semMovimentos
    }

    /// Um movimento que já está na Lume, para não importar duas vezes.
    struct Existente: Sendable {
        var data: Date
        var titulo: String
        var valor: Decimal
        var tipo: TipoTransacao
    }

    // MARK: - Ler

    /// Os bancos portugueses ainda exportam muito em Windows-1252.
    static func ler(_ dados: Data, calendario: Calendar = .current) throws -> [Linha] {
        let texto = String(data: dados, encoding: .utf8)
            ?? String(data: dados, encoding: .windowsCP1252)
            ?? String(data: dados, encoding: .isoLatin1)
            ?? ""
        return try ler(texto, calendario: calendario)
    }

    static func ler(_ texto: String, calendario: Calendar = .current) throws -> [Linha] {
        let linhas = texto
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let separador = separador(de: linhas)
        let tabela = linhas.map { campos($0, separador: separador) }

        guard let (indice, colunas) = tabela.prefix(40).enumerated().lazy
            .compactMap({ i, linha in Colunas(cabecalho: linha).map { (i, $0) } })
            .first
        else { throw Erro.formatoDesconhecido }

        let resultado = tabela.dropFirst(indice + 1).compactMap { colunas.linha($0, calendario: calendario) }
        guard !resultado.isEmpty else { throw Erro.semMovimentos }
        return resultado
    }

    /// O que aparecer mais vezes nas primeiras linhas: `;`, `,` ou tabulação.
    static func separador(de linhas: [String]) -> Character {
        let amostra = linhas.prefix(20)
        return [";", "\t", ","].max { a, b in
            amostra.reduce(0) { $0 + $1.filter { $0 == a }.count }
                < amostra.reduce(0) { $0 + $1.filter { $0 == b }.count }
        } ?? ";"
    }

    /// Divide uma linha respeitando as aspas ("Continente, Lisboa").
    static func campos(_ linha: String, separador: Character) -> [String] {
        var campos: [String] = []
        var atual = ""
        var entreAspas = false
        var anterior: Character?
        for caractere in linha {
            if caractere == "\"" {
                // Duas aspas seguidas dentro de aspas são uma aspa.
                if entreAspas, anterior == "\"" { atual.append("\"") }
                entreAspas.toggle()
            } else if caractere == separador, !entreAspas {
                campos.append(atual.trimmingCharacters(in: .whitespaces))
                atual = ""
            } else {
                atual.append(caractere)
            }
            anterior = caractere
        }
        campos.append(atual.trimmingCharacters(in: .whitespaces))
        return campos
    }

    // MARK: - Colunas

    private struct Colunas {
        var data: Int
        var descricao: Int?
        var valor: Int?
        var debito: Int?
        var credito: Int?
        /// Revolut: "COMPLETED", "REVERTED"…
        var estado: Int?

        init?(cabecalho: [String]) {
            let nomes = cabecalho.map(ImportadorDeExtratos.normalizar)
            func primeira(_ pistas: [String], excepto: [String] = []) -> Int? {
                for pista in pistas {
                    if let i = nomes.firstIndex(where: { nome in
                        nome.contains(pista) && !excepto.contains { nome.contains($0) }
                    }) { return i }
                }
                return nil
            }
            guard let data = primeira(["data mov", "data lanc", "data da operacao", "data operacao", "started date", "completed date", "data", "date"])
            else { return nil }
            self.data = data
            descricao = primeira(["descricao", "description", "descritivo", "designacao", "movimento", "detalhe", "referencia", "merchant", "concept"],
                                 excepto: ["data"])
            debito = primeira(["debito", "debit", "saida", "levantamento"])
            credito = primeira(["credito", "credit", "entrada", "deposito"])
            valor = primeira(["montante", "valor", "amount", "importancia", "quantia"],
                             excepto: ["data", "saldo", "balance", "debito", "credito"])
            estado = primeira(["state", "estado"])
            guard valor != nil || debito != nil || credito != nil else { return nil }
        }

        func linha(_ campos: [String], calendario: Calendar) -> Linha? {
            func campo(_ i: Int?) -> String? {
                guard let i, i < campos.count else { return nil }
                let texto = campos[i]
                return texto.isEmpty ? nil : texto
            }
            guard let textoDaData = campo(data),
                  let data = ImportadorDeExtratos.data(textoDaData, calendario: calendario)
            else { return nil }
            if let estado = campo(estado).map(ImportadorDeExtratos.normalizar),
               ["reverted", "declined", "failed", "pending", "anulado", "pendente"].contains(estado) {
                return nil
            }

            let assinado: Decimal
            if let texto = campo(valor), let numero = ImportadorDeExtratos.numero(texto) {
                assinado = numero
            } else {
                let saida = campo(debito).flatMap(ImportadorDeExtratos.numero).map { abs($0) } ?? .zero
                let entrada = campo(credito).flatMap(ImportadorDeExtratos.numero).map { abs($0) } ?? .zero
                assinado = entrada - saida
            }
            guard assinado != .zero else { return nil }

            let descricao = campo(descricao).map(ImportadorDeExtratos.limparDescricao) ?? ""
            return Linha(
                data: data,
                descricao: descricao.isEmpty ? String(localized: "Movimento do banco") : descricao,
                valor: abs(assinado),
                tipo: assinado < .zero ? .despesa : .receita
            )
        }
    }

    // MARK: - Números, datas e descrições

    /// "−1.234,56 €", "1,234.56", "12,5", "-3.40", "40,00-" → Decimal com sinal.
    static func numero(_ texto: String) -> Decimal? {
        var limpo = texto.replacingOccurrences(of: "\u{2212}", with: "-")
        let negativoNoFim = limpo.trimmingCharacters(in: .whitespaces).hasSuffix("-")
        limpo = String(limpo.filter { $0.isNumber || $0 == "," || $0 == "." || $0 == "-" })
        let negativo = limpo.hasPrefix("-") || negativoNoFim
        limpo.removeAll { $0 == "-" }
        guard limpo.contains(where: \.isNumber) else { return nil }

        let virgula = limpo.lastIndex(of: ",")
        let ponto = limpo.lastIndex(of: ".")
        switch (virgula, ponto) {
        case let (v?, p?):
            // O último dos dois é o decimal; o outro agrupa os milhares.
            if v > p {
                limpo.removeAll { $0 == "." }
                limpo = limpo.replacingOccurrences(of: ",", with: ".")
            } else {
                limpo.removeAll { $0 == "," }
            }
        case (_?, nil):
            limpo = limpo.replacingOccurrences(of: ",", with: ".")
        case let (nil, p?):
            // "1.234" com três dígitos depois e um só ponto é um milhar.
            let depois = limpo[limpo.index(after: p)...]
            if depois.count == 3, !limpo.hasPrefix("0.") {
                limpo.removeAll { $0 == "." }
            }
        case (nil, nil):
            break
        }
        guard let valor = Decimal(string: limpo, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return negativo ? -valor : valor
    }

    /// "06-11-2026", "06/11/26", "06.11.2026", "2026-11-06", "2026-11-06 14:03:11".
    static func data(_ texto: String, calendario: Calendar) -> Date? {
        let partes = texto.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard partes.count >= 3 else { return nil }
        var componentes = DateComponents()
        if partes[0] > 31 {
            (componentes.year, componentes.month, componentes.day) = (partes[0], partes[1], partes[2])
        } else {
            let ano = partes[2] < 100 ? 2000 + partes[2] : partes[2]
            (componentes.day, componentes.month, componentes.year) = (partes[0], partes[1], ano)
        }
        if partes.count >= 5 {
            componentes.hour = partes[3]
            componentes.minute = partes[4]
        } else {
            componentes.hour = 12
        }
        guard let mes = componentes.month, (1...12).contains(mes),
              let dia = componentes.day, (1...31).contains(dia)
        else { return nil }
        return calendario.date(from: componentes)
    }

    /// "COMPRA 4396 CONTINENTE LISBOA CONTACTLESS" → "Continente Lisboa".
    static func limparDescricao(_ texto: String) -> String {
        let ruido: Set<String> = [
            "compra", "compras", "pag", "pag.", "pagamento", "pagto", "trf", "transf", "transferencia",
            "contactless", "c/d", "cartao", "card", "mb", "pos", "apple", "pay", "debito", "direto", "dd",
        ]
        let palavras = texto
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        var uteis: [String] = []
        for palavra in palavras {
            let chave = normalizar(palavra)
            // Os números de cartão e as datas coladas não dizem nada.
            if ruido.contains(chave) || palavra.allSatisfy({ $0.isNumber || $0 == "/" || $0 == "-" || $0 == "*" }) {
                continue
            }
            uteis.append(palavra)
        }
        let junto = (uteis.isEmpty ? palavras : uteis).joined(separator: " ")
        // Os extratos vêm em maiúsculas; em minúsculas lê-se melhor.
        return junto == junto.uppercased() ? junto.capitalized(with: Locale(identifier: "pt_PT")) : junto
    }

    static func normalizar(_ texto: String) -> String {
        texto.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_PT"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Duplicados

    /// Já registado? O Apple Pay regista no dia da compra; o banco pode
    /// lançar uns dias depois, com outro nome. Mesmo valor e tipo, até 3
    /// dias de distância, e o nome a bater certo (ou o mesmo dia).
    static func eDuplicado(_ linha: Linha, entre existentes: [Existente], calendario: Calendar = .current) -> Bool {
        let palavrasDaLinha = palavras(linha.descricao)
        return existentes.contains { existente in
            guard existente.tipo == linha.tipo, existente.valor == linha.valor else { return false }
            let dias = abs(calendario.dateComponents(
                [.day],
                from: calendario.startOfDay(for: existente.data),
                to: calendario.startOfDay(for: linha.data)
            ).day ?? 99)
            guard dias <= 3 else { return false }
            return dias == 0 || !palavrasDaLinha.isDisjoint(with: palavras(existente.titulo))
        }
    }

    private static func palavras(_ texto: String) -> Set<String> {
        Set(normalizar(texto).split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 3 })
    }
}

import Foundation

/// Formatação monetária na moeda escolhida (`Moeda`) e com as convenções
/// da região do iPhone — em pt-PT, "1 092,90 €".
nonisolated enum FormatadorDeMoeda {
    static var localidade: Locale { .current }

    /// "1 092,90 €" e "−44,05 €": espaço nos milhares e o sinal de menos
    /// tipográfico (nunca o hífen).
    static func texto(_ valor: Decimal) -> String {
        texto(valor, codigo: Moeda.atual, localidade: localidade)
    }

    static func texto(_ valor: Decimal, codigo: String, localidade: Locale) -> String {
        comMenos(agrupado(valor.formatted(.currency(code: codigo).locale(localidade))))
    }

    /// Sempre em euros, seja qual for a moeda escolhida: o Descobrir fala
    /// de regras portuguesas, e esses valores são euros.
    static func emEuros(_ valor: Decimal) -> String {
        texto(valor, codigo: "EUR", localidade: localidade)
    }

    /// Junta o símbolo da moeda a um texto só com números ("121 / 160"),
    /// do lado em que a região o põe: "121 / 160 €" ou "$121 / 160".
    static func comSimbolo(_ numeros: String, codigo: String = Moeda.atual, localidade: Locale = localidade) -> String {
        let simbolo = Moeda.simbolo(codigo, localidade: localidade)
        let exemplo = Decimal(1).formatted(.currency(code: codigo).locale(localidade))
        let antes = exemplo.range(of: simbolo).map { $0.lowerBound < (exemplo.firstIndex(where: \.isNumber) ?? exemplo.endIndex) } ?? false
        return antes ? simbolo + numeros : numeros + "\u{00A0}" + simbolo
    }

    /// Só o símbolo: "€", "$".
    static var simbolo: String { Moeda.simbolo(Moeda.atual, localidade: localidade) }

    /// Troca o hífen do formatador pelo sinal de menos "−".
    static func comMenos(_ texto: String) -> String {
        texto.replacingOccurrences(of: "-", with: "\u{2212}")
    }

    /// Para o VoiceOver: "quinze euros e setenta cêntimos". Fora do euro em
    /// português, o VoiceOver já lê bem o texto formatado.
    static func falado(_ valor: Decimal, codigo: String = Moeda.atual, localidade: Locale = localidade) -> String {
        guard codigo == "EUR", localidade.language.languageCode == .portuguese else {
            return texto(valor, codigo: codigo, localidade: localidade)
        }
        let absoluto = valor < .zero ? -valor : valor
        let euros = (absoluto as NSDecimalNumber).intValue
        let centimos = (((absoluto - Decimal(euros)) * 100) as NSDecimalNumber).intValue
        let extenso = NumberFormatter()
        extenso.numberStyle = .spellOut
        extenso.locale = localidade
        let nomeDosEuros = extenso.string(from: euros as NSNumber) ?? "\(euros)"
        var frase = "\(nomeDosEuros) \(euros == 1 ? "euro" : "euros")"
        if centimos > 0 {
            let nomeDosCentimos = extenso.string(from: centimos as NSNumber) ?? "\(centimos)"
            frase += " e \(nomeDosCentimos) \(centimos == 1 ? "cêntimo" : "cêntimos")"
        }
        return valor < .zero ? "menos \(frase)" : frase
    }

    /// O CLDR do pt-PT só agrupa a partir de 10 000 — mas o design escreve
    /// "1 092,90 €". Insere o espaço fino a cada 3 dígitos da parte inteira.
    private static func agrupado(_ original: String) -> String {
        guard let fim = original.firstIndex(of: ",") else { return original }
        var inicio = fim
        while inicio > original.startIndex,
              original[original.index(before: inicio)].isNumber {
            inicio = original.index(before: inicio)
        }
        let digitos = Array(original[inicio..<fim])
        guard digitos.count > 3 else { return original }
        var resultado = ""
        for (indice, digito) in digitos.enumerated() {
            if indice > 0, (digitos.count - indice) % 3 == 0 {
                resultado.append("\u{00A0}")
            }
            resultado.append(digito)
        }
        return original.replacingCharacters(in: inicio..<fim, with: resultado)
    }

    /// Valor sempre positivo, para frases como "Hoje já passaste 6,20 €".
    static func textoAbsoluto(_ valor: Decimal) -> String {
        texto(valor < .zero ? -valor : valor)
    }

    /// Euros inteiros para pares "121 / 160 €" — o € escreve-se uma vez, no fim.
    static func textoEmEurosInteiros(_ valor: Decimal) -> String {
        "\((valor as NSDecimalNumber).intValue)"
    }

    /// Inteiros com milhares agrupados e sem decimais: "2 100".
    /// Negativos também: "−2 100" (o sinal fica fora dos grupos).
    static func textoInteiroAgrupado(_ valor: Decimal) -> String {
        let negativo = valor < .zero
        let digitos = Array(textoEmEurosInteiros(negativo ? -valor : valor))
        let sinal = negativo && digitos != ["0"] ? "\u{2212}" : ""
        guard digitos.count > 3 else { return sinal + String(digitos) }
        var resultado = sinal
        for (indice, digito) in digitos.enumerated() {
            if indice > 0, (digitos.count - indice) % 3 == 0 {
                resultado.append("\u{00A0}")
            }
            resultado.append(digito)
        }
        return resultado
    }

    /// Sem símbolo: inteiro quando não há cêntimos ("441", "2 100"), senão "142,80".
    /// Os milhares agrupam-se nos dois casos, para o campo de valor não mudar de
    /// aspeto quando se escrevem cêntimos ("1 500" e "1 500,50", não "1500" e "1 500,50").
    static func textoSimples(_ valor: Decimal) -> String {
        let inteiro = Decimal((valor as NSDecimalNumber).intValue)
        guard valor != inteiro else { return textoInteiroAgrupado(valor) }
        return comMenos(agrupado(valor.formatted(.number.precision(.fractionLength(2)).locale(localidade))))
    }
}

/// O formato dos campos de valor: escreve como o resto da app ("1 450,00 €")
/// e aceita o que a pessoa escrever ("1450", "1 450,5", "12.50 €").
nonisolated struct FormatoDeEuros: ParseableFormatStyle {
    var parseStrategy: Estrategia { Estrategia() }

    func format(_ valor: Decimal) -> String {
        FormatadorDeMoeda.texto(valor)
    }

    struct Estrategia: ParseStrategy {
        /// Para decidir "1.500" (um só separador e três dígitos): é decimal
        /// se for o separador decimal da região, senão é de milhares.
        var localidade: Locale = FormatadorDeMoeda.localidade

        /// Aceita "1 450,5 €", "$12.50" e "1,234.56": o último separador
        /// é o decimal, os outros são milhares.
        func parse(_ texto: String) throws -> Decimal {
            let negativo = texto.contains("-") || texto.contains("\u{2212}")
            var limpo = texto.filter { $0.isNumber || $0 == "," || $0 == "." }
            guard !limpo.isEmpty else { return .zero }
            if let ultimo = limpo.lastIndex(where: { $0 == "," || $0 == "." }) {
                let decimais = limpo[limpo.index(after: ultimo)...]
                let inteiros = limpo[..<ultimo].filter(\.isNumber)
                let separador = limpo[ultimo]
                let decimalDaRegiao = localidade.decimalSeparator?.first ?? ","
                let soMilhares = decimais.count == 3
                    && (limpo.filter({ $0 == separador }).count > 1 || separador != decimalDaRegiao)
                limpo = soMilhares ? inteiros + decimais : inteiros + "." + decimais
            }
            guard let valor = Decimal(string: limpo, locale: Locale(identifier: "en_US_POSIX")) else {
                throw CocoaError(.formatting)
            }
            return negativo ? -valor : valor
        }
    }
}

nonisolated extension FormatStyle where Self == FormatoDeEuros {
    /// `TextField(value:format: .euros)`.
    static var euros: FormatoDeEuros { FormatoDeEuros() }
}

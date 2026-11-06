import Foundation

/// Lê os alertas que os bancos mandam por SMS ou email a cada movimento —
/// "Compra de 23,40 EUR em CONTINENTE com o cartão …1234" — e tira o valor,
/// a loja e se é despesa ou receita. Chega pela automação "Mensagem" ou
/// "Email" dos Atalhos; cada banco escreve à sua maneira, por isso lê-se
/// pelas palavras, não por um formato fixo. O que não for um movimento
/// (códigos, avisos de saldo) devolve `nil` e é ignorado em silêncio.
nonisolated enum LeitorDeAlertas {
    struct Alerta: Equatable, Sendable {
        var valor: Decimal
        var tipo: TipoTransacao
        var loja: String?
    }

    struct Recente: Sendable {
        var valor: Decimal
        var tipo: TipoTransacao
        var data: Date
    }

    static func ler(_ texto: String) -> Alerta? {
        let plano = ImportadorDeExtratos.normalizar(texto)
            .replacingOccurrences(of: "\n", with: " ")
        guard !naoEMovimento(plano), let (valor, fimDoValor) = primeiroValor(em: plano) else { return nil }

        let receita = ["recebeu", "recebida", "recebido", "creditad", "a credito", "deposito", "reembolso", "devolucao", "transferencia de entrada"]
            .contains { plano.contains($0) }
        let tipo: TipoTransacao = receita ? .receita : .despesa
        return Alerta(valor: valor, tipo: tipo, loja: loja(em: texto, plano: plano, depoisDe: fimDoValor, receita: receita))
    }

    /// O mesmo valor e tipo há menos de 15 minutos: o alerta de uma compra
    /// que o Apple Pay já registou, ou o SMS e o email do mesmo movimento.
    static func eDuplicado(_ alerta: Alerta, agora: Date, entre recentes: [Recente]) -> Bool {
        recentes.contains {
            $0.valor == alerta.valor && $0.tipo == alerta.tipo && abs(agora.timeIntervalSince($0.data)) < 15 * 60
        }
    }

    // MARK: - Peças

    private static func naoEMovimento(_ plano: String) -> Bool {
        ["codigo", "password", "palavra-passe", "recusad", "rejeitad", "cancelad", "nao autorizad", "pre-autoriza"]
            .contains { plano.contains($0) }
    }

    /// O primeiro valor com moeda que não seja o saldo. Devolve também onde
    /// acaba, porque a loja vem quase sempre a seguir.
    private static func primeiroValor(em plano: String) -> (Decimal, String.Index)? {
        // Com separador de milhares ("1.450,00", "1 450,00") ou sem ("23,40").
        let padrao = /(?:(eur|€)\s?)?(-?\d{1,3}(?:[.\s]\d{3})+(?:,\d{1,2})?(?!\d)|-?\d+(?:[.,]\d{1,2})?(?!\d))(?:\s?(eur|€))?/
        for correspondencia in plano.matches(of: padrao) {
            let (_, antes, numero, depois) = correspondencia.output
            guard antes != nil || depois != nil else { continue }
            let anterior = plano[plano.index(correspondencia.range.lowerBound, offsetBy: -min(25, plano.distance(from: plano.startIndex, to: correspondencia.range.lowerBound)))..<correspondencia.range.lowerBound]
            if anterior.contains("saldo") || anterior.contains("limite") { continue }
            guard let valor = ImportadorDeExtratos.numero(String(numero)), valor != .zero else { continue }
            return (abs(valor), correspondencia.range.upperBound)
        }
        return nil
    }

    /// "… em CONTINENTE LISBOA com o cartão" → "Continente Lisboa". Numa
    /// receita, quem pagou vem depois de "de"; numa despesa, depois de
    /// "em", "a" ou "para".
    private static func loja(em original: String, plano: String, depoisDe fim: String.Index, receita: Bool) -> String? {
        let resto = String(plano[fim...])
        let originalResto = String(original.replacingOccurrences(of: "\n", with: " ").suffix(resto.count))
        let marcadores = receita ? [" de ", " do ", " da "] : [" em ", " no ", " na ", " a ", " para ", " ao "]
        guard let inicio = marcadores
            .compactMap({ marcador in resto.range(of: marcador).map { ($0, marcador) } })
            .filter({ !resto[$0.0.upperBound...].hasPrefix("cartao") && !resto[$0.0.upperBound...].hasPrefix("conta") })
            .min(by: { $0.0.lowerBound < $1.0.lowerBound })?.0
        else { return nil }

        let deslocamento = resto.distance(from: resto.startIndex, to: inicio.upperBound)
        var nome = String(originalResto.dropFirst(deslocamento))
        let fins = [" com o", " com cart", " c/ ", " no cartao", " no cartão", " no dia", " em ", " a ", ". ", ", ", "saldo", "Saldo", " as ", " às ", " dia "]
        for fim in fins {
            if let corte = nome.range(of: fim) { nome = String(nome[..<corte.lowerBound]) }
        }
        nome = nome.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        guard !nome.isEmpty, nome.count <= 60 else { return nil }
        return ImportadorDeExtratos.limparDescricao(nome)
    }
}

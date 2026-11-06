import Foundation

/// O que se compra sempre igual — o café a 0,80 €, o passe, o pão — para
/// registar com um toque no Registar e no widget. Conta-se nos últimos
/// dois meses: a mesma loja (ou descrição), o mesmo valor e o mesmo tipo,
/// pelo menos três vezes. As contas fixas ficam de fora: já entram sozinhas.
nonisolated enum ComprasHabituais {
    struct Registo: Sendable {
        var titulo: String
        var descricao: String
        var loja: String?
        var valor: Decimal
        var tipo: TipoTransacao
        var nomeDaCategoria: String?
        var data: Date
        var eContaFixa = false
    }

    struct Habitual: Equatable, Sendable, Codable {
        /// Estável enquanto a compra for a mesma: é o que o widget envia.
        var chave: String
        var titulo: String
        var descricao: String
        var loja: String?
        var valor: Decimal
        var tipo: TipoTransacao
        var nomeDaCategoria: String?
        var vezes: Int
    }

    static func calcular(
        _ registos: [Registo],
        hoje: Date = .now,
        dias: Int = 60,
        minimo: Int = 3,
        maximo: Int = 4,
        calendario: Calendar = .current
    ) -> [Habitual] {
        guard let inicio = calendario.date(byAdding: .day, value: -dias, to: hoje) else { return [] }
        let recentes = registos
            .filter { !$0.eContaFixa && $0.data >= inicio && $0.data <= hoje && $0.valor > .zero }
            .sorted { $0.data > $1.data }

        // A ordem de `recentes` faz do primeiro de cada grupo o mais recente:
        // é dele que vêm a categoria e o nome como estão agora.
        var grupos: [String: (registo: Registo, vezes: Int, ultima: Date)] = [:]
        var ordem: [String] = []
        for registo in recentes {
            let chave = chave(titulo: registo.titulo, valor: registo.valor, tipo: registo.tipo)
            if let atual = grupos[chave] {
                grupos[chave] = (atual.registo, atual.vezes + 1, atual.ultima)
            } else {
                grupos[chave] = (registo, 1, registo.data)
                ordem.append(chave)
            }
        }

        return ordem
            .compactMap { chave -> (Habitual, Date)? in
                guard let grupo = grupos[chave], grupo.vezes >= minimo else { return nil }
                let r = grupo.registo
                return (Habitual(
                    chave: chave, titulo: r.titulo, descricao: r.descricao, loja: r.loja,
                    valor: r.valor, tipo: r.tipo, nomeDaCategoria: r.nomeDaCategoria, vezes: grupo.vezes
                ), grupo.ultima)
            }
            // Mais vezes primeiro; em empate, o usado há menos tempo.
            .sorted { $0.0.vezes != $1.0.vezes ? $0.0.vezes > $1.0.vezes : $0.1 > $1.1 }
            .prefix(maximo)
            .map(\.0)
    }

    /// "despesa|cafe|0.8": sem maiúsculas nem acentos, para "Café" e "cafe"
    /// contarem juntos.
    static func chave(titulo: String, valor: Decimal, tipo: TipoTransacao) -> String {
        let nome = titulo
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_PT"))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return "\(tipo.rawValue)|\(nome)|\(NSDecimalNumber(decimal: valor).stringValue)"
    }
}

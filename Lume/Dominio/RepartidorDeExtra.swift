import Foundation

/// O dinheiro que entra a meio do mês, quando a divisão do início do mês já
/// está feita: para onde vai cada euro, por cima dos limites que já existem.
///
/// A ordem é a de quem arruma a casa: primeiro tapar o que passou do limite,
/// depois dar folga ao que está quase, depois as metas com prazo e, no fim,
/// o resto na proporção da divisão do início do mês. Ao cêntimo, sem perdas.
nonisolated enum RepartidorDeExtra {
    struct CategoriaDoMes: Sendable {
        var nome: String
        /// O limite da divisão do início do mês (`orcamentoMensal`).
        var base: Decimal?
        /// O limite deste mês, já com reforços anteriores.
        var limite: Decimal?
        var gasto: Decimal
    }

    enum Destino: Codable, Hashable, Sendable {
        case categoria(String)
        case meta(UUID, String)
        case folga
    }

    enum Motivo: Codable, Equatable, Sendable {
        case tapaExcesso(Decimal)
        case quaseNoLimite
        case metaComPrazo(porMes: Decimal)
        case proporcao
        case folga
    }

    struct Parte: Codable, Equatable, Sendable {
        var destino: Destino
        var valor: Decimal
        var motivo: Motivo
    }

    static func propor(
        valor: Decimal,
        categorias: [CategoriaDoMes],
        metas: [AnaliseDaLumi.MetaF],
        hoje: Date,
        calendario: Calendar = .current
    ) -> [Parte] {
        var restante = centimos(valor, .down)
        guard restante > .zero else { return [] }
        var partes: [Parte] = []

        func dar(_ destino: Destino, _ quanto: Decimal, _ motivo: Motivo) {
            let quanto = min(centimos(quanto, .down), restante)
            guard quanto > .zero else { return }
            restante -= quanto
            // Só se junta à parte com o mesmo destino e o mesmo motivo — o
            // texto de cada linha tem de explicar o valor que mostra.
            if let i = partes.firstIndex(where: { $0.destino == destino && $0.motivo == motivo }) {
                partes[i].valor += quanto
            } else {
                partes.append(Parte(destino: destino, valor: quanto, motivo: motivo))
            }
        }

        // 1. Tapar o que passou do limite, do maior buraco para o menor.
        let excessos = categorias
            .compactMap { c -> (String, Decimal)? in
                guard let limite = c.limite, limite > .zero, c.gasto > limite else { return nil }
                return (c.nome, c.gasto - limite)
            }
            .sorted { $0.1 > $1.1 }
        for (nome, excesso) in excessos {
            dar(.categoria(nome), excesso, .tapaExcesso(excesso))
        }

        // 2. Folga para o que está a 90% ou mais: até 10% da base, e no
        //    total nunca mais de metade do que sobra — o resto do plano
        //    também conta.
        var paraQuase = centimos(restante / 2, .down)
        for c in categorias {
            guard paraQuase > .zero, let limite = c.limite, limite > .zero, c.gasto <= limite,
                  c.gasto >= limite * Decimal(string: "0.9")! else { continue }
            let quanto = min(centimos((c.base ?? limite) / 10, .down), paraQuase)
            paraQuase -= quanto
            dar(.categoria(c.nome), quanto, .quaseNoLimite)
        }

        // 3. Metas com prazo: até metade do que sobra, sem passar do que
        //    falta por mês para chegar a tempo.
        let comPrazo = metas.compactMap { meta -> (AnaliseDaLumi.MetaF, Decimal)? in
            guard let prazo = meta.prazo, prazo > hoje, meta.alvo > meta.poupado else { return nil }
            let meses = max(1, calendario.dateComponents([.month], from: hoje, to: prazo).month ?? 1)
            return (meta, centimos((meta.alvo - meta.poupado) / Decimal(meses), .up))
        }
        if !comPrazo.isEmpty {
            var paraMetas = centimos(restante / 2, .down)
            for (meta, porMes) in comPrazo.sorted(by: { $0.1 > $1.1 }) where paraMetas > .zero {
                let quanto = min(porMes, paraMetas)
                paraMetas -= quanto
                dar(.meta(meta.id, meta.nome), quanto, .metaComPrazo(porMes: porMes))
            }
        }

        // 4. O resto na proporção da divisão do início do mês, entre as três
        //    categorias com mais plano — cêntimos espalhados por todas não
        //    ajudam ninguém.
        let comBase = Array(categorias
            .filter { ($0.base ?? .zero) > .zero }
            .sorted { ($0.base ?? 0) > ($1.base ?? 0) }
            .prefix(3))
        let totalDasBases = comBase.reduce(Decimal.zero) { $0 + ($1.base ?? .zero) }
        if restante > .zero, totalDasBases > .zero {
            let aRepartir = restante
            var dado = Decimal.zero
            var proporcionais: [(String, Decimal)] = []
            for c in comBase {
                let quanto = centimos(aRepartir * (c.base ?? .zero) / totalDasBases, .down)
                proporcionais.append((c.nome, quanto))
                dado += quanto
            }
            // Os cêntimos que sobram do arredondamento vão, um a um, para as maiores bases.
            var sobra = aRepartir - dado
            let ordem = proporcionais.indices.sorted { (comBase[$0].base ?? 0) > (comBase[$1].base ?? 0) }
            var i = 0
            while sobra > .zero, !ordem.isEmpty {
                proporcionais[ordem[i % ordem.count]].1 += Decimal(string: "0.01")!
                sobra -= Decimal(string: "0.01")!
                i += 1
            }
            for (nome, quanto) in proporcionais {
                dar(.categoria(nome), quanto, .proporcao)
            }
        }

        // 5. O que não teve destino fica de folga no mês.
        if restante > .zero {
            dar(.folga, restante, .folga)
        }
        return partes
    }

    private static func centimos(_ valor: Decimal, _ modo: NSDecimalNumber.RoundingMode) -> Decimal {
        var entrada = valor
        var saida = Decimal()
        NSDecimalRound(&saida, &entrada, 2, modo)
        return saida
    }
}

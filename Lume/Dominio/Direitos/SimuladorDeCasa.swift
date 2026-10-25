import Foundation

/// Contas de casa: a prestação do crédito e o IMT Jovem.
nonisolated enum SimuladorDeCasa {
    /// Prestação mensal pela fórmula francesa (a que os bancos usam).
    static func prestacao(capital: Decimal, taxaAnual: Decimal, anos: Int) -> Decimal {
        let meses = max(1, anos * 12)
        guard taxaAnual > 0 else { return Arredondar.centimos(capital / Decimal(meses)) }
        let taxaMensal = taxaAnual / 12
        var fator = Decimal(1)
        for _ in 0..<meses { fator *= 1 + taxaMensal }
        return Arredondar.centimos(capital * taxaMensal * fator / (fator - 1))
    }

    /// `nil` quando o pacote não tem os limites deste ano.
    static func imtJovemIsento(preco: Decimal, idade: Int, primeiraHabitacao: Bool, parametros: [String: Decimal]) -> Bool? {
        guard let limite = parametros["imt.jovem.limiteIsencaoTotal"],
              let idadeMaxima = parametros["imt.jovem.idadeMaxima"]
        else { return nil }
        return primeiraHabitacao && Decimal(idade) <= idadeMaxima && preco <= limite
    }
}

nonisolated enum Arredondar {
    static func centimos(_ valor: Decimal) -> Decimal {
        var entrada = valor
        var resultado = Decimal()
        NSDecimalRound(&resultado, &entrada, 2, .plain)
        return resultado
    }
}

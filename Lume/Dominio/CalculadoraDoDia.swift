import Foundation

/// Toda a matemática do número diário. Sem SwiftUI nem SwiftData:
/// recebe valores, devolve valores. É aqui que "a app faz as contas" —
/// a IA nunca toca nestes números.
///
/// `nonisolated` porque é lógica pura, utilizável em qualquer contexto de
/// concorrência (o projeto usa isolação MainActor por defeito).
nonisolated enum CalculadoraDoDia {

    struct Despesa: Equatable {
        var valor: Decimal
        var data: Date
        /// Pagamentos de recorrentes são excluídos das despesas variáveis,
        /// porque o valor da recorrente já foi descontado ao mês inteiro.
        var ehPagamentoDeRecorrente: Bool

        init(valor: Decimal, data: Date, ehPagamentoDeRecorrente: Bool = false) {
            self.valor = valor
            self.data = data
            self.ehPagamentoDeRecorrente = ehPagamentoDeRecorrente
        }
    }

    struct Entrada {
        var hoje: Date
        var calendario: Calendar = .current
        /// `nil` quando o utilizador ainda não definiu o rendimento do mês.
        var rendimentoEsperado: Decimal?
        var poupancaPlaneada: Decimal = .zero
        /// Valores das recorrentes ativas deste mês.
        var recorrentesAtivas: [Decimal] = []
        /// Despesas do mês corrente; as de outros meses são ignoradas.
        var despesasDoMes: [Despesa] = []
    }

    struct Dia: Equatable {
        var disponivelDoMes: Decimal
        /// Pode ser negativo — a interface mostra-o com calma, sem alarmes.
        var hojePodesGastar: Decimal
        var gastoHoje: Decimal
        /// Dias até ao fim do mês, incluindo hoje.
        var diasRestantes: Int

        // A conta que se mostra em todos os ecrãs, e que bate sempre certo:
        // rendimento = gasto do mês + reservado + disponível agora.

        /// Todas as despesas do mês, contas fixas pagas e hoje incluídos.
        var gastoDoMes: Decimal = .zero
        /// Poupança planeada + contas fixas ainda por pagar este mês.
        var reservado: Decimal = .zero
        /// O que sobra depois de tudo o que já se gastou e do reservado.
        var disponivelAgora: Decimal = .zero
        /// O número do dia: quanto ainda podes gastar hoje, já com o que
        /// gastaste hoje descontado. Ver `podesGastar(diasDepois:)`.
        var porDia: Decimal = .zero
        /// O orçamento variável repartido por todos os dias do mês.
        var quotaDiaria: Decimal = .zero
        /// O dia do mês de hoje (1…31).
        var diaDoMes: Int = 1

        // O ritmo mede só o gasto do dia a dia: as contas fixas pagam-se de
        // uma vez (a renda no dia 1) e punham o mês "acima do ritmo" logo
        // no início.

        /// Despesas do mês sem as contas fixas.
        var gastoVariavel: Decimal = .zero
        /// O rendimento menos a poupança planeada e as contas fixas.
        var orcamentoVariavel: Decimal = .zero

        /// O gasto variável ideal até hoje: o orçamento variável a ritmo constante.
        func idealAteHoje(dia: Int, diasNoMes: Int) -> Decimal {
            (max(orcamentoVariavel, .zero) * Decimal(dia) / Decimal(max(diasNoMes, 1))).arredondadoACentimos()
        }

        func noRitmo(dia: Int, diasNoMes: Int) -> Bool {
            gastoVariavel <= idealAteHoje(dia: dia, diasNoMes: diasNoMes)
        }

        /// Quanto se pode gastar daqui a `k` dias (0 = hoje), se nada mais
        /// for gasto até lá. O que não se gasta passa para o dia seguinte:
        /// com 6 € por dia e nada gasto hoje, amanhã são 12 €. Quem passa
        /// do dia não fica a zero dias seguidos: nesse caso vale o que sobra
        /// do mês repartido pelos dias que faltam, o maior dos dois. Nenhum
        /// deles deixa gastar mais do que o que resta do mês.
        func podesGastar(diasDepois k: Int = 0) -> Decimal {
            let faltam = diasRestantes - k
            guard faltam > 0 else { return .zero }
            let acumulado = quotaDiaria * Decimal(diaDoMes + k) - gastoVariavel
            let repartido = k == 0
                ? (orcamentoVariavel - (gastoVariavel - gastoHoje)) / Decimal(faltam) - gastoHoje
                : (orcamentoVariavel - gastoVariavel) / Decimal(faltam)
            return max(acumulado, repartido).arredondadoACentimos()
        }

        /// A parte do número de hoje que vem de dias em que se gastou menos.
        var sobraDeDiasAnteriores: Decimal {
            max(porDia + gastoHoje - quotaDiaria, .zero).arredondadoACentimos()
        }
    }

    enum Resultado: Equatable {
        case semRendimento
        case calculado(Dia)
    }

    static func calcular(_ entrada: Entrada) -> Resultado {
        guard let rendimento = entrada.rendimentoEsperado else {
            return .semRendimento
        }

        let calendario = entrada.calendario
        let inicioDeHoje = calendario.startOfDay(for: entrada.hoje)

        let variaveisDoMes = entrada.despesasDoMes.filter { despesa in
            !despesa.ehPagamentoDeRecorrente
                && calendario.isDate(despesa.data, equalTo: entrada.hoje, toGranularity: .month)
        }
        let gastoAteOntem = variaveisDoMes
            .filter { $0.data < inicioDeHoje }
            .reduce(Decimal.zero) { $0 + $1.valor }
        let gastoHoje = variaveisDoMes
            .filter { calendario.isDate($0.data, inSameDayAs: entrada.hoje) }
            .reduce(Decimal.zero) { $0 + $1.valor }

        let totalRecorrentes = entrada.recorrentesAtivas.reduce(Decimal.zero, +)
        let disponivelDoMes = rendimento
            - entrada.poupancaPlaneada
            - totalRecorrentes
            - gastoAteOntem

        let diasNoMes = calendario.range(of: .day, in: .month, for: entrada.hoje)?.count ?? 30
        let diaAtual = calendario.component(.day, from: entrada.hoje)
        let diasRestantes = diasNoMes - diaAtual + 1

        // A conta visível: tudo o que saiu este mês, mais o que está
        // reservado (poupança e contas fixas que ainda não foram pagas).
        let doMes = entrada.despesasDoMes.filter {
            calendario.isDate($0.data, equalTo: entrada.hoje, toGranularity: .month)
        }
        let gastoDoMes = doMes.reduce(Decimal.zero) { $0 + $1.valor }
        let pagoEmFixas = doMes.filter(\.ehPagamentoDeRecorrente).reduce(Decimal.zero) { $0 + $1.valor }
        let fixasPorPagar = max(totalRecorrentes - pagoEmFixas, .zero)
        let reservado = entrada.poupancaPlaneada + fixasPorPagar
        let disponivelAgora = rendimento - gastoDoMes - reservado

        let orcamentoVariavel = rendimento - entrada.poupancaPlaneada - totalRecorrentes
        var dia = Dia(
            disponivelDoMes: disponivelDoMes,
            hojePodesGastar: .zero,
            gastoHoje: gastoHoje,
            diasRestantes: diasRestantes,
            gastoDoMes: gastoDoMes,
            reservado: reservado,
            disponivelAgora: disponivelAgora,
            quotaDiaria: max(orcamentoVariavel, .zero) / Decimal(diasNoMes),
            diaDoMes: diaAtual,
            gastoVariavel: gastoAteOntem + gastoHoje,
            orcamentoVariavel: orcamentoVariavel
        )
        dia.porDia = dia.podesGastar()
        dia.hojePodesGastar = dia.porDia
        return .calculado(dia)
    }
}

nonisolated extension Decimal {
    /// Arredonda a 2 casas decimais (cêntimos), meio-para-cima (`.plain`).
    func arredondadoACentimos() -> Decimal {
        var original = self
        var resultado = Decimal()
        NSDecimalRound(&resultado, &original, 2, .plain)
        return resultado
    }
}

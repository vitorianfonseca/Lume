import Foundation

/// Converte datas relativas ("hoje", "ontem", "sexta", "dia 3") ou
/// explícitas em `Date`.
/// É sempre código Swift a resolver datas — nunca o modelo de linguagem.
nonisolated enum ResolutorDeDatas {
    static func resolver(
        _ texto: String,
        emRelacaoA hoje: Date,
        calendario: Calendar = .current
    ) -> Date {
        let limpo = texto.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        switch limpo {
        case "", "hoje":
            return hoje
        case "ontem":
            return recuar(1, desde: hoje, calendario: calendario)
        case "anteontem":
            return recuar(2, desde: hoje, calendario: calendario)
        default:
            break
        }

        if let diaDaSemana = diaDaSemana(limpo) {
            return ultimo(diaDaSemana, ate: hoje, calendario: calendario)
        }

        // "há 3 dias" (o interpretador por regras normaliza "3 days ago")
        if let correspondencia = limpo.firstMatch(of: /^h[áa]\s+(\d{1,3})\s+dias?$/),
           let dias = Int(correspondencia.1) {
            return recuar(dias, desde: hoje, calendario: calendario)
        }

        // "dia 3" — o dia 3 mais recente: deste mês, ou do anterior se ainda
        // não chegou.
        if let correspondencia = limpo.firstMatch(of: /^(?:dia|day)\s+(\d{1,2})$/),
           let dia = Int(correspondencia.1) {
            return ultimo(dia: dia, ate: hoje, calendario: calendario) ?? hoje
        }

        // "AAAA-MM-DD" (o formato pedido ao modelo para datas explícitas)
        if let correspondencia = limpo.firstMatch(of: /^(\d{4})-(\d{1,2})-(\d{1,2})$/) {
            return data(
                ano: Int(correspondencia.1),
                mes: Int(correspondencia.2),
                dia: Int(correspondencia.3),
                calendario: calendario
            ) ?? hoje
        }

        // "DD/MM" ou "DD/MM/AAAA", como se escreve em Portugal
        if let correspondencia = limpo.firstMatch(of: /^(\d{1,2})\/(\d{1,2})(?:\/(\d{4}))?$/) {
            let mes = Int(correspondencia.2), dia = Int(correspondencia.1)
            if let ano = correspondencia.3.flatMap({ Int($0) }) {
                return data(ano: ano, mes: mes, dia: dia, calendario: calendario) ?? hoje
            }
            // Sem ano, vale o mais próximo de hoje: "30/12" dito em janeiro
            // é do ano passado, não de dezembro que vem.
            let esteAno = calendario.component(.year, from: hoje)
            return [esteAno - 1, esteAno, esteAno + 1]
                .compactMap { data(ano: $0, mes: mes, dia: dia, calendario: calendario) }
                .min { abs($0.timeIntervalSince(hoje)) < abs($1.timeIntervalSince(hoje)) }
                ?? hoje
        }

        return hoje
    }

    /// Nomes dos dias da semana → número do `Calendar` (domingo = 1).
    private static let diasDaSemana: [String: Int] = [
        "domingo": 1, "segunda": 2, "segunda-feira": 2, "terça": 3, "terca": 3, "terça-feira": 3,
        "terca-feira": 3, "quarta": 4, "quarta-feira": 4, "quinta": 5, "quinta-feira": 5,
        "sexta": 6, "sexta-feira": 6, "sábado": 7, "sabado": 7,
        "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
    ]

    /// O número do dia da semana, se o texto for só um nome de dia
    /// ("sexta", "na sexta", "last friday").
    static func diaDaSemana(_ texto: String) -> Int? {
        let semPrefixo = texto
            .replacing(/^(?:na|no|last|on)\s+/, with: "")
        return diasDaSemana[semPrefixo]
    }

    /// O último dia com esse nome até hoje, inclusive: "sexta" dita numa
    /// sexta é hoje, porque as despesas registam-se depois de acontecerem.
    private static func ultimo(_ diaDaSemana: Int, ate hoje: Date, calendario: Calendar) -> Date {
        let atual = calendario.component(.weekday, from: hoje)
        return recuar((atual - diaDaSemana + 7) % 7, desde: hoje, calendario: calendario)
    }

    private static func ultimo(dia: Int, ate hoje: Date, calendario: Calendar) -> Date? {
        let componentes = calendario.dateComponents([.year, .month, .day], from: hoje)
        guard let mes = componentes.month, let ano = componentes.year, let diaDeHoje = componentes.day else {
            return nil
        }
        if dia <= diaDeHoje {
            return data(ano: ano, mes: mes, dia: dia, calendario: calendario)
        }
        return data(ano: mes == 1 ? ano - 1 : ano, mes: mes == 1 ? 12 : mes - 1, dia: dia, calendario: calendario)
    }

    private static func recuar(_ dias: Int, desde data: Date, calendario: Calendar) -> Date {
        calendario.date(byAdding: .day, value: -dias, to: data) ?? data
    }

    private static func data(ano: Int?, mes: Int?, dia: Int?, calendario: Calendar) -> Date? {
        // Meio-dia para o dia não mudar com fusos horários ou hora de verão.
        let componentes = DateComponents(year: ano, month: mes, day: dia, hour: 12)
        guard let data = calendario.date(from: componentes),
              calendario.component(.day, from: data) == dia else {
            return nil  // rejeita datas impossíveis (ex.: 31/02)
        }
        return data
    }
}

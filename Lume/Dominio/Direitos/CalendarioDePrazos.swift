import Foundation

nonisolated struct PrazoMarcado: Identifiable, Hashable, Sendable {
    let prazo: PrazoAnual
    let data: Date
    /// 0 quando é hoje.
    let diasAte: Int

    var id: String { prazo.id }
}

/// Os prazos anuais na próxima data em que caem (hoje inclusive).
nonisolated enum CalendarioDePrazos {
    static func proximos(
        _ pacote: PacoteDePais,
        respostas: Respostas,
        hoje: Date,
        calendario: Calendar,
        limite: Int = 10
    ) -> [PrazoMarcado] {
        let inicioDeHoje = calendario.startOfDay(for: hoje)
        let anoAtual = calendario.component(.year, from: hoje)
        let completas = respostas.comDerivados(hoje: hoje, calendario: calendario)

        let marcados: [PrazoMarcado] = pacote.visiveis(pacote.prazos).compactMap { prazo in
            // Só os prazos que sabemos que são teus: um prazo de outro ramo
            // (ou de uma pergunta ainda sem resposta) é ruído — ela via o
            // e-Fatura e o IMI sem nada terem a ver com ela.
            if let condicao = prazo.mostrarSe, condicao.avaliar(completas) != .sim { return nil }
            let anos = prazo.ano.map { [$0] } ?? [anoAtual, anoAtual + 1]
            guard let data = anos
                .compactMap({ dataDoPrazo(prazo, ano: $0, calendario: calendario) })
                .first(where: { $0 >= inicioDeHoje })
            else { return nil }
            let dias = calendario.dateComponents([.day], from: inicioDeHoje, to: data).day ?? 0
            return PrazoMarcado(prazo: prazo, data: data, diasAte: dias)
        }
        return Array(marcados.sorted { $0.data < $1.data }.prefix(limite))
    }

    private static func dataDoPrazo(_ prazo: PrazoAnual, ano: Int, calendario: Calendar) -> Date? {
        guard let inicioDoMes = calendario.date(from: DateComponents(year: ano, month: prazo.mes, day: 1)) else { return nil }
        if prazo.ultimoDiaDoMes {
            return calendario.date(byAdding: DateComponents(month: 1, day: -1), to: inicioDoMes)
        }
        let diasNoMes = calendario.range(of: .day, in: .month, for: inicioDoMes)?.count ?? 28
        return calendario.date(from: DateComponents(year: ano, month: prazo.mes, day: min(prazo.dia, diasNoMes)))
    }
}

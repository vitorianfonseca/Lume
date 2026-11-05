import Foundation
import Testing
@testable import Lume

struct NotificadorDoDiaTests {
    private var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return c
    }

    private func data(_ dia: Int, _ mes: Int, _ hora: Int) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: hora))!
    }

    /// Novembro tem 30 dias: 300 € para o dia a dia são 10 € por dia.
    private func numero(_ dia: Int, _ hora: Int, gasto: Decimal) -> CalculadoraDoDia.Dia {
        let resultado = CalculadoraDoDia.calcular(.init(
            hoje: data(dia, 11, hora),
            calendario: calendario,
            rendimentoEsperado: 300,
            despesasDoMes: [.init(valor: gasto, data: data(5, 11, 12))]
        ))
        guard case .calculado(let numero) = resultado else { fatalError() }
        return numero
    }

    @Test("Antes das 8h, o aviso de hoje leva o número do Resumo")
    func antesDasOito() {
        // 10 de novembro, 90 € gastos: no ritmo, 10 € para hoje.
        let avisos = NotificadorDoDia.planear(numero(10, 7, gasto: 90), hoje: data(10, 11, 7), calendario: calendario)
        #expect(avisos.count == 7)
        #expect(avisos[0].disparo == data(10, 11, 8))
        #expect(avisos[0].valor == 10)
        // Se nada for gasto, o que sobra passa para o dia seguinte.
        #expect(avisos[1].valor == 20)
        #expect(avisos[2].valor == 30)
    }

    @Test("Depois das 8h, começa amanhã")
    func depoisDasOito() {
        let avisos = NotificadorDoDia.planear(numero(10, 14, gasto: 90), hoje: data(10, 11, 14), calendario: calendario)
        #expect(avisos.count == 6)
        #expect(avisos[0].disparo == data(11, 11, 8))
        #expect(avisos[0].valor == 20)
    }

    @Test("Num mês novo não há número")
    func mesSeguinte() {
        // 29 de novembro, de tarde: amanhã é o último dia; depois, dezembro.
        let avisos = NotificadorDoDia.planear(numero(29, 20, gasto: 280), hoje: data(29, 11, 20), calendario: calendario)
        #expect(avisos[0].valor == 20)
        #expect(avisos[1].disparo == data(1, 12, 8))
        #expect(avisos[1].valor == nil)
    }
}

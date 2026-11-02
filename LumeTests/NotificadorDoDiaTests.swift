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

    @Test("Antes das 8h, o aviso de hoje leva o número do Resumo")
    func antesDasOito() {
        // 10 de novembro: faltam 21 dias, hoje incluído.
        let avisos = NotificadorDoDia.planear(disponivelAgora: 420, diasRestantes: 21, hoje: data(10, 11, 7), calendario: calendario)
        #expect(avisos.count == 7)
        #expect(avisos[0].disparo == data(10, 11, 8))
        #expect(avisos[0].valor == 20)
        // Amanhã, se nada mais for gasto: 420 / 20.
        #expect(avisos[1].valor == 21)
    }

    @Test("Depois das 8h, começa amanhã")
    func depoisDasOito() {
        let avisos = NotificadorDoDia.planear(disponivelAgora: 420, diasRestantes: 21, hoje: data(10, 11, 14), calendario: calendario)
        #expect(avisos.count == 6)
        #expect(avisos[0].disparo == data(11, 11, 8))
        #expect(avisos[0].valor == 21)
    }

    @Test("Num mês novo não há número")
    func mesSeguinte() {
        // 29 de novembro, de tarde: amanhã é o último dia; depois, dezembro.
        let avisos = NotificadorDoDia.planear(disponivelAgora: 60, diasRestantes: 2, hoje: data(29, 11, 20), calendario: calendario)
        #expect(avisos[0].valor == 60)
        #expect(avisos[1].disparo == data(1, 12, 8))
        #expect(avisos[1].valor == nil)
    }
}

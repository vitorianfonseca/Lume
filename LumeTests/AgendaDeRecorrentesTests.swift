import Foundation
import Testing
@testable import Lume

@Suite("Agenda das contas fixas: a próxima vez que vencem")
struct AgendaDeRecorrentesTests {
    private let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()

    private func dia(_ ano: Int, _ mes: Int, _ dia: Int, hora: Int = 0) -> Date {
        calendario.date(from: DateComponents(year: ano, month: mes, day: dia, hour: hora))!
    }

    private func proxima(_ diaDoMes: Int, aPartirDe hoje: Date) -> Date {
        AgendaDeRecorrentes.proximaOcorrencia(diaDoMes: diaDoMes, aPartirDe: hoje, calendario: calendario)
    }

    @Test("Ainda não chegou o dia: vence este mês")
    func aindaEsteMes() {
        #expect(proxima(20, aPartirDe: dia(2026, 4, 10, hora: 15)) == dia(2026, 4, 20))
    }

    @Test("Hoje conta, mesmo ao fim do dia")
    func hojeIncluido() {
        #expect(proxima(10, aPartirDe: dia(2026, 4, 10, hora: 23)) == dia(2026, 4, 10))
    }

    @Test("O dia já passou: vence no mês seguinte")
    func mesSeguinte() {
        #expect(proxima(5, aPartirDe: dia(2026, 4, 10)) == dia(2026, 5, 5))
    }

    @Test("Em dezembro, o mês seguinte é janeiro do ano novo")
    func viradaDoAno() {
        #expect(proxima(3, aPartirDe: dia(2026, 12, 20)) == dia(2027, 1, 3))
    }

    @Test("Dia 31 num mês de 30 dias cai no último dia")
    func diaQueNaoExiste() {
        #expect(proxima(31, aPartirDe: dia(2026, 4, 2)) == dia(2026, 4, 30))
    }

    @Test("Dia 30 a partir do fim de janeiro cai a 28 de fevereiro (29 em ano bissexto)")
    func fevereiro() {
        #expect(proxima(30, aPartirDe: dia(2026, 1, 31)) == dia(2026, 2, 28))
        #expect(proxima(30, aPartirDe: dia(2028, 1, 31)) == dia(2028, 2, 29))
    }

    @Test("Dia fora do intervalo (0 ou 40) não volta para trás nem salta meses")
    func diaForaDoIntervalo() {
        #expect(proxima(0, aPartirDe: dia(2026, 4, 10)) == dia(2026, 5, 1))
        #expect(proxima(40, aPartirDe: dia(2026, 4, 10)) == dia(2026, 4, 30))
    }
}

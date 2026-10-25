import Foundation
import Testing
@testable import Lume

/// A data de nascimento é um dia do calendário, não um instante: a idade não
/// pode mudar por a pessoa abrir a app noutro fuso horário.
@Suite("Dia civil")
struct DiaCivilTests {
    private typealias A = AjudantesDeDireitos

    private static let madrid: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendario
    }()

    @Test("Escolhida às 23:40 em Lisboa, a idade sobe no dia certo vista de Madrid")
    func idadeNoutroFuso() throws {
        let escolhida = A.calendario.date(from: DateComponents(year: 1990, month: 6, day: 15, hour: 23, minute: 40))!
        let guardada = DataDoPacote.diaCivil(escolhida, calendario: A.calendario)
        let respostas = Respostas(valores: ["dataDeNascimento": .data(guardada)])

        func idade(em dia: Int) -> ValorDeResposta? {
            let hoje = Self.madrid.date(from: DateComponents(year: 2026, month: 6, day: dia, hour: 9))!
            return respostas.comDerivados(hoje: hoje, calendario: Self.madrid)["idade"]
        }
        #expect(idade(em: 14) == .numero(35))
        #expect(idade(em: 15) == .numero(36))
    }
}

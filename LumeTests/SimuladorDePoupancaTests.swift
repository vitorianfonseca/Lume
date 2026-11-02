import Foundation
import Testing
@testable import Lume

struct SimuladorDePoupancaTests {
    @Test("Sem juros é só dividir")
    func semJuros() throws {
        let r = try #require(SimuladorDePoupanca.calcular(objetivo: 12000, meses: 120))
        #expect(r.porMes == 100)
        #expect(r.juros == 0)
    }

    @Test("O que já tens conta")
    func comInicial() throws {
        let r = try #require(SimuladorDePoupanca.calcular(objetivo: 10000, jaTens: 4000, meses: 60))
        #expect(r.porMes == 100)
    }

    @Test("Com juros poupa-se menos por mês")
    func comJuros() throws {
        let r = try #require(SimuladorDePoupanca.calcular(objetivo: 12000, meses: 120, taxaAnual: 0.03))
        // Anuidade a 0,25% ao mês durante 120 meses: ~85,87 €.
        #expect(r.porMes > 85 && r.porMes < 86.5)
        #expect(r.juros > 1600)
    }

    @Test("Se o que tens chega, não há conta")
    func jaChega() {
        #expect(SimuladorDePoupanca.calcular(objetivo: 1000, jaTens: 1000, meses: 12) == nil)
        #expect(SimuladorDePoupanca.calcular(objetivo: 1000, meses: 0) == nil)
    }

    @Test("Meses até uma idade")
    func mesesAteIdade() {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        let nascimento = c.date(from: DateComponents(year: 2005, month: 3, day: 10))!
        let hoje = c.date(from: DateComponents(year: 2026, month: 11, day: 2))!
        // 30 anos a 10/3/2035: 100 meses completos.
        #expect(SimuladorDePoupanca.meses(ate: 30, nascimento: nascimento, hoje: hoje, calendario: c) == 100)
        #expect(SimuladorDePoupanca.meses(ate: 20, nascimento: nascimento, hoje: hoje, calendario: c) == nil)
    }
}

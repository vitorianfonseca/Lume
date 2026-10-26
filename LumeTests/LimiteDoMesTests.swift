import Foundation
import Testing
@testable import Lume

@Suite("Limite do mês: a base mais os reforços desse mês")
struct LimiteDoMesTests {
    @Test("Só os reforços do próprio mês contam")
    func soOsDoMes() {
        let limite = LimiteDoMes.efetivo(
            base: 100,
            reforcos: [(ano: 2026, mes: 10, valor: 10), (ano: 2026, mes: 9, valor: 5)],
            ano: 2026, mes: 10
        )
        #expect(limite == 110)
    }

    @Test("Sem base, o reforço passa a ser o limite do mês")
    func semBaseComReforco() {
        #expect(LimiteDoMes.efetivo(base: nil, reforcos: [(ano: 2026, mes: 10, valor: 10)], ano: 2026, mes: 10) == 10)
    }

    @Test("Sem base nem reforços, não há limite")
    func semNada() {
        #expect(LimiteDoMes.efetivo(base: nil, reforcos: [(ano: 2026, mes: 9, valor: 10)], ano: 2026, mes: 10) == nil)
    }
}

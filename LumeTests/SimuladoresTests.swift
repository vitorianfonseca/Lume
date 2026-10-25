import Foundation
import Testing
@testable import Lume

@Suite("Simuladores: atividade, casa e dívidas")
struct SimuladoresTests {
    private typealias A = AjudantesDeDireitos

    // MARK: Casa

    @Test("Prestação pela fórmula francesa")
    func prestacaoConhecida() {
        #expect(SimuladorDeCasa.prestacao(capital: 150_000, taxaAnual: A.dec("0.03"), anos: 30) == A.dec("632.41"))
    }

    @Test("Prestação sem juros divide o capital pelos meses")
    func prestacaoSemJuros() {
        #expect(SimuladorDeCasa.prestacao(capital: 12_000, taxaAnual: 0, anos: 1) == 1000)
    }

    @Test("IMT Jovem: no limite está isento, um cêntimo acima já não")
    func imtJovemNoLimite() {
        let parametros: [String: Decimal] = ["imt.jovem.limiteIsencaoTotal": A.dec("330539"), "imt.jovem.idadeMaxima": 35]
        #expect(SimuladorDeCasa.imtJovemIsento(preco: A.dec("330539"), idade: 30, primeiraHabitacao: true, parametros: parametros) == true)
        #expect(SimuladorDeCasa.imtJovemIsento(preco: A.dec("330539.01"), idade: 30, primeiraHabitacao: true, parametros: parametros) == false)
        #expect(SimuladorDeCasa.imtJovemIsento(preco: 200_000, idade: 36, primeiraHabitacao: true, parametros: parametros) == false)
        #expect(SimuladorDeCasa.imtJovemIsento(preco: 200_000, idade: 30, primeiraHabitacao: false, parametros: parametros) == false)
        #expect(SimuladorDeCasa.imtJovemIsento(preco: 200_000, idade: 30, primeiraHabitacao: true, parametros: [:]) == nil)
    }

    // MARK: Dívidas

    @Test("Custo real de uma compra a prestações")
    func custoRealParcelas() {
        let custo = PlanoDeDividas.custoReal(preco: 120, prestacao: A.dec("42.33"), numero: 3)
        #expect(custo.total == A.dec("126.99"))
        #expect(custo.extra == A.dec("6.99"))
    }

    private var dividas: [DividaParaPlano] {
        [
            DividaParaPlano(id: UUID(), saldo: 1000, taxaAnual: A.dec("0.05"), prestacao: 50),
            DividaParaPlano(id: UUID(), saldo: 3000, taxaAnual: A.dec("0.20"), prestacao: 100),
        ]
    }

    @Test("Avalanche paga menos juros do que a bola de neve quando a dívida pequena tem a taxa baixa")
    func avalancheMenosJuros() throws {
        let inicio = A.data(2026, 11, 1)
        let neve = try #require(PlanoDeDividas.simular(dividas, extraMensal: 50, metodo: .bolaDeNeve, inicio: inicio, calendario: A.calendario))
        let avalanche = try #require(PlanoDeDividas.simular(dividas, extraMensal: 50, metodo: .avalanche, inicio: inicio, calendario: A.calendario))
        #expect(avalanche.jurosTotais < neve.jurosTotais)
        #expect(avalanche.meses > 0)
        #expect(A.calendario.dateComponents([.month], from: inicio, to: avalanche.dataLivre).month == avalanche.meses)
    }

    @Test("Se a prestação não cobre os juros, não há data de 'livre'")
    func prestacaoQueNaoCobreJuros() {
        let divida = [DividaParaPlano(id: UUID(), saldo: 10_000, taxaAnual: A.dec("0.24"), prestacao: 100)]
        #expect(PlanoDeDividas.simular(divida, extraMensal: 0, metodo: .avalanche, inicio: A.data(2026, 11, 1), calendario: A.calendario) == nil)
    }

    // MARK: Atividade

    private let parametros: [String: Decimal] = [
        "atividade.coeficienteServicos": AjudantesDeDireitos.dec("0.75"),
        "ss.independente.baseIncidencia": AjudantesDeDireitos.dec("0.70"),
        "ss.independente.taxa": AjudantesDeDireitos.dec("0.214"),
        "irs.escalao.1.limite": 10_000,
        "irs.escalao.1.taxa": AjudantesDeDireitos.dec("0.10"),
        "irs.escalao.2.taxa": AjudantesDeDireitos.dec("0.30"),
        "irc.taxaPME": AjudantesDeDireitos.dec("0.15"),
        "irc.limitePME": 50_000,
        "irc.taxaNormal": AjudantesDeDireitos.dec("0.19"),
    ]

    @Test("Recibos verdes: no primeiro ano não há Segurança Social; o IRS é por escalões")
    func recibosVerdesPrimeiroAnoSemSS() throws {
        let entrada = EntradaDeAtividade(faturacaoAnual: 20_000, despesasAnuais: 0, primeiroAno: true)
        let r = try #require(SimuladorDeAtividade.recibosVerdes(entrada, parametros: parametros))
        #expect(r.segurancaSocial == 0)
        #expect(r.rendimentoTributavel == 15_000)
        // 10 000 × 10% + 5 000 × 30%
        #expect(r.irsEstimado == 2500)
        #expect(r.liquido == 17_500)
    }

    @Test("Recibos verdes depois do primeiro ano: Segurança Social sobre 70% da faturação")
    func recibosVerdesComSS() throws {
        let entrada = EntradaDeAtividade(faturacaoAnual: 20_000, despesasAnuais: 0, primeiroAno: false)
        let r = try #require(SimuladorDeAtividade.recibosVerdes(entrada, parametros: parametros))
        #expect(r.segurancaSocial == 2996)
        #expect(r.reservaMensal == A.dec("458"))
    }

    @Test("Sociedade: IRC com taxa de PME até ao limite")
    func sociedade() throws {
        let entrada = EntradaDeAtividade(faturacaoAnual: 80_000, despesasAnuais: 20_000, primeiroAno: false)
        let r = try #require(SimuladorDeAtividade.sociedade(entrada, parametros: parametros))
        // 50 000 × 15% + 10 000 × 19%
        #expect(r.irsEstimado == 9400)
        #expect(r.liquido == 50_600)
        #expect(!r.pressupostos.isEmpty)
    }

    @Test("Sem parâmetros, os simuladores não inventam números")
    func semParametrosDaNil() {
        let entrada = EntradaDeAtividade(faturacaoAnual: 20_000, despesasAnuais: 0, primeiroAno: true)
        #expect(SimuladorDeAtividade.recibosVerdes(entrada, parametros: [:]) == nil)
        #expect(SimuladorDeAtividade.sociedade(entrada, parametros: [:]) == nil)
    }
}

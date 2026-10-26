import Foundation
import Testing
@testable import Lume

@Suite("IRS: deduções do ano a partir dos movimentos")
struct DeducoesDoIRSTests {
    private typealias A = AjudantesDeDireitos

    private let parametros: [String: Decimal] = [
        "irs.saude.taxa": AjudantesDeDireitos.dec("0.15"),
        "irs.saude.teto": 1000,
    ]

    @Test("Aplica a taxa, o teto, e diz quanto falta para o teto")
    func aplicaTaxaETeto() throws {
        let despesas = [DespesaParaIRS(tipo: .saude, valor: 2000, data: A.data(2026, 3, 1))]
        let linhas = DeducoesDoIRS.calcular(despesas, ano: 2026, parametros: parametros, calendario: A.calendario)
        let saude = try #require(linhas.first { $0.tipo == .saude })
        #expect(saude.despesa == 2000)
        #expect(saude.deducao == 300)
        #expect(saude.teto == 1000)
        #expect(saude.faltaParaOTeto == A.dec("4666.67"))
    }

    @Test("Acima do teto, a dedução fica no teto e já não falta nada")
    func acimaDoTeto() throws {
        let despesas = [DespesaParaIRS(tipo: .saude, valor: 8000, data: A.data(2026, 3, 1))]
        let saude = try #require(DeducoesDoIRS.calcular(despesas, ano: 2026, parametros: parametros, calendario: A.calendario).first)
        #expect(saude.deducao == 1000)
        #expect(saude.faltaParaOTeto == 0)
    }

    @Test("Um tipo sem parâmetros no pacote não é calculado")
    func semParametroNaoCalcula() {
        let despesas = [DespesaParaIRS(tipo: .educacao, valor: 500, data: A.data(2026, 3, 1))]
        #expect(DeducoesDoIRS.calcular(despesas, ano: 2026, parametros: parametros, calendario: A.calendario).isEmpty)
    }

    @Test("Só contam as despesas do ano pedido")
    func soOAnoPedido() throws {
        let despesas = [
            DespesaParaIRS(tipo: .saude, valor: 100, data: A.data(2025, 12, 31)),
            DespesaParaIRS(tipo: .saude, valor: 200, data: A.data(2026, 1, 1)),
        ]
        let saude = try #require(DeducoesDoIRS.calcular(despesas, ano: 2026, parametros: parametros, calendario: A.calendario).first)
        #expect(saude.despesa == 200)
    }

    @Test("Sugere o tipo pelo nome da categoria, sem ligar a acentos")
    func sugestaoPorNome() {
        #expect(DeducoesDoIRS.sugestao(paraCategoria: "saude") == .saude)
        #expect(DeducoesDoIRS.sugestao(paraCategoria: "Educação") == .educacao)
        #expect(DeducoesDoIRS.sugestao(paraCategoria: "Restauração") == .ivaFatura)
        #expect(DeducoesDoIRS.sugestao(paraCategoria: "Lazer") == nil)
    }

    @Test("A categoria guarda o tipo de dedução")
    func categoriaGuardaDeducao() {
        let categoria = Categoria(nome: "Saúde", simbolo: "cross", corHex: "C9A45A")
        #expect(categoria.deducao == nil)
        categoria.deducao = .saude
        #expect(categoria.deducaoRaw == "saude")
        #expect(categoria.deducao == .saude)
    }

    @Test("O teto do PPR depende da idade: 400 € abaixo dos 35, 350 € até aos 50, 300 € depois")
    func tetoDoPPRPelaIdade() throws {
        let ppr: [String: Decimal] = [
            "irs.ppr.taxa": A.dec("0.20"), "irs.ppr.teto": 300,
            "irs.ppr.teto.menos35": 400, "irs.ppr.teto.ate50": 350,
        ]
        let despesas = [DespesaParaIRS(tipo: .ppr, valor: 5000, data: A.data(2026, 3, 1))]
        func teto(_ idade: Int?) throws -> Decimal? {
            try #require(DeducoesDoIRS.calcular(despesas, ano: 2026, parametros: ppr, calendario: A.calendario, idade: idade).first).teto
        }
        #expect(try teto(27) == 400)
        #expect(try teto(35) == 350)
        #expect(try teto(50) == 350)
        #expect(try teto(51) == 300)
        // Sem idade, fica o mais baixo — para não prometer de mais.
        #expect(try teto(nil) == 300)
    }
}

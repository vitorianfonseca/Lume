import Foundation
import Testing
@testable import Lume

@Suite("Exemplos do Registar: todos percebidos pelas regras")
struct ExemplosDeRegistoTests {
    private let categorias = ["Supermercado", "Restauração", "Transportes", "Casa", "Subscrições", "Saúde", "Lazer"]

    private let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()

    // Terça, 21 de abril de 2026, ao meio-dia.
    private var hoje: Date {
        calendario.date(from: DateComponents(year: 2026, month: 4, day: 21, hour: 12))!
    }

    /// Os exemplos numa língua da app, lidos do catálogo compilado.
    private func exemplos(em lingua: String) throws -> [String] {
        let caminho = try #require(Bundle.main.path(forResource: lingua, ofType: "lproj"))
        return ExemplosDeRegisto.textos(em: try #require(Bundle(path: caminho)))
    }

    @Test("Em português e em inglês, cada exemplo dá um valor")
    func todosPercebidos() async throws {
        for lingua in ["pt-PT", "en"] {
            let textos = try exemplos(em: lingua)
            #expect(textos.count == 4)
            for texto in textos {
                let proposta = try await InterpretadorPorRegras().interpretar(texto, categorias: categorias, hoje: hoje)
                #expect(proposta.valor > 0, "\(lingua): \(texto)")
            }
        }
    }

    @Test("A tradução inglesa é mesmo inglesa")
    func traducaoInglesa() throws {
        #expect(try exemplos(em: "en").contains("dinner friday 20"))
        #expect(try exemplos(em: "pt-PT").contains("jantar sexta 20"))
    }

    @Test("O exemplo do dia da semana cai na última sexta, o da receita é receita")
    func dataEReceita() async throws {
        for lingua in ["pt-PT", "en"] {
            let textos = try exemplos(em: lingua)
            let jantar = try await InterpretadorPorRegras().interpretar(textos[1], categorias: categorias, hoje: hoje)
            #expect(jantar.valor == 20, "\(lingua)")
            #expect(calendario.isDate(jantar.data, inSameDayAs: calendario.date(from: DateComponents(year: 2026, month: 4, day: 17))!), "\(lingua)")

            let uber = try await InterpretadorPorRegras().interpretar(textos[2], categorias: categorias, hoje: hoje)
            #expect(calendario.isDate(uber.data, inSameDayAs: calendario.date(from: DateComponents(year: 2026, month: 4, day: 20))!), "\(lingua)")

            let salario = try await InterpretadorPorRegras().interpretar(textos[3], categorias: categorias, hoje: hoje)
            #expect(salario.tipo == .receita, "\(lingua)")
            #expect(salario.valor == 1450, "\(lingua)")
        }
    }
}

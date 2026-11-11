import Foundation
import Testing
@testable import Lume

@Suite("Regras de garantia: leitura do ficheiro e valores de reserva")
struct RegrasDeGarantiaTests {
    private func decodificar(_ json: String) throws -> RegrasDeGarantia {
        try JSONDecoder().decode(RegrasDeGarantia.self, from: Data(json.utf8))
    }

    @Test("O valor mínimo vem como texto e lê-se com ponto decimal, em qualquer língua")
    func valorMinimoComoTexto() throws {
        let regras = try decodificar("""
        {"duracaoLegalEmMeses": 36, "valorMinimoPorDefeito": "50.50",
         "categoriasSugeridas": ["Casa"], "revistoEm": "2026-01-01", "fonte": "x"}
        """)
        #expect(regras.valorMinimoPorDefeito == Decimal(string: "50.5"))
        #expect(regras.duracaoLegalEmMeses == 36)
        #expect(regras.categoriasSugeridas == ["Casa"])
    }

    @Test("Um valor mínimo que não é número cai para 50, em vez de bloquear a leitura")
    func valorMinimoInvalidoCaiParaCinquenta() throws {
        let regras = try decodificar("""
        {"duracaoLegalEmMeses": 24, "valorMinimoPorDefeito": "cinquenta",
         "categoriasSugeridas": [], "revistoEm": "2026-01-01", "fonte": "x"}
        """)
        #expect(regras.valorMinimoPorDefeito == 50)
    }

    @Test("Um ficheiro sem a duração legal não é aceite")
    func semDuracaoFalha() {
        #expect(throws: (any Error).self) {
            try decodificar("""
            {"valorMinimoPorDefeito": "50", "categoriasSugeridas": [],
             "revistoEm": "2026-01-01", "fonte": "x"}
            """)
        }
    }

    @Test("O ficheiro de regras que vai na app tem valores plausíveis")
    func ficheiroDaAppEPlausivel() throws {
        // Lê o JSON do repositório, para o teste não depender do bundle do alvo de testes.
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Lume/Recursos/RegrasDeGarantia.json")
        let regras = try JSONDecoder().decode(RegrasDeGarantia.self, from: Data(contentsOf: url))
        #expect(regras.duracaoLegalEmMeses > 0)
        #expect(regras.valorMinimoPorDefeito > 0)
        #expect(!regras.categoriasSugeridas.isEmpty)
        #expect(!regras.fonte.isEmpty)
    }
}

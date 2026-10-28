import Foundation
import Testing
@testable import Lume

@Suite("Lume Plus: o que é pago e quem o tem")
struct LumePlusTests {
    @Test("Qualquer uma das assinaturas dá o Plus; outras compras não")
    func temPlusComQualquerPlano() {
        #expect(LumePlus.temPlus(comprados: [LumePlus.mensal]))
        #expect(LumePlus.temPlus(comprados: [LumePlus.anual]))
        #expect(!LumePlus.temPlus(comprados: []))
        #expect(!LumePlus.temPlus(comprados: ["com.vitoriafonseca.lume.outra"]))
    }

    @Test("O essencial é grátis: registar, orçamento, direitos e cópia nunca pedem Plus")
    func essencialGratis() {
        #expect(LumePlus.precisaDePlus(.explica))
        #expect(LumePlus.precisaDePlus(.simuladores))
        #expect(LumePlus.precisaDePlus(.planoDeDividas))
        #expect(LumePlus.precisaDePlus(.temasExtra))
        #expect(LumePlus.Funcionalidade.allCases.count == 5)
    }

    @Test("Os temas base são grátis; os outros pedem Plus")
    func temasBaseGratis() {
        #expect(!LumePlus.temaPrecisaDePlus("ouro-branco"))
        #expect(!LumePlus.temaPrecisaDePlus("marfim"))
        #expect(LumePlus.temaPrecisaDePlus("salva"))
    }

    @Test("A poupança do plano anual face a 12 meses do mensal")
    func poupancaDoAnual() {
        #expect(LumePlus.poupancaDoAnual(mensal: Decimal(string: "2.99")!, anual: Decimal(string: "24.99")!) == 30)
        #expect(LumePlus.poupancaDoAnual(mensal: 0, anual: 10) == nil)
    }

    @Test("Instalada pelo Xcode (perfil de programador) tem Plus; App Store, TestFlight e simulador não")
    func versaoDeProgramador() {
        let programador = """
        <plist><dict><key>Entitlements</key><dict>
            <key>get-task-allow</key>
            <true/>
        </dict></dict></plist>
        """
        let distribuicao = """
        <plist><dict><key>Entitlements</key><dict>
            <key>get-task-allow</key>
            <false/>
        </dict></dict></plist>
        """
        #expect(LumePlus.versaoDeProgramador(perfil: programador))
        #expect(!LumePlus.versaoDeProgramador(perfil: distribuicao))
        // App Store e simulador: não há perfil embutido.
        #expect(!LumePlus.versaoDeProgramador(perfil: nil))
    }
}

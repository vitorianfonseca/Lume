import Foundation
import Testing
@testable import Lume

struct SessaoAppleTests {
    @Test("Do nome da Apple fica o nome próprio")
    func nomeProprio() {
        var nome = PersonNameComponents()
        nome.givenName = "Inês"
        nome.familyName = "Moura"
        #expect(SessaoApple.nomeParaPerfil(nome) == "Inês")
    }

    @Test("Sem nome próprio, usa o que a Apple der")
    func soApelido() {
        var nome = PersonNameComponents()
        nome.familyName = "Moura"
        #expect(SessaoApple.nomeParaPerfil(nome) == "Moura")
    }

    @Test("Sem nome (a Apple só o envia na primeira vez), não muda nada")
    func semNome() {
        #expect(SessaoApple.nomeParaPerfil(nil) == nil)
        #expect(SessaoApple.nomeParaPerfil(PersonNameComponents()) == nil)
        var espacos = PersonNameComponents()
        espacos.givenName = "  "
        #expect(SessaoApple.nomeParaPerfil(espacos) == nil)
    }
}

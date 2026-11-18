import Foundation
import Testing
@testable import Lume

@Suite("Cópia cifrada com palavra-passe")
struct CifraDaCopiaTests {
    // Poucas iterações: os testes não precisam do custo real.
    private let rapido: UInt32 = 10_000
    private let original = Data(#"{"versao":1,"categorias":[]}"#.utf8)

    @Test("Cifrar e decifrar devolve os mesmos bytes")
    func idaEVolta() throws {
        let cifrado = try CifraDaCopia.cifrar(original, palavraPasse: "segredo", iteracoes: rapido)
        #expect(try CifraDaCopia.decifrar(cifrado, palavraPasse: "segredo") == original)
    }

    @Test("O ficheiro cifrado é reconhecido e não deixa ver o conteúdo")
    func reconhece() throws {
        let cifrado = try CifraDaCopia.cifrar(original, palavraPasse: "segredo", iteracoes: rapido)
        #expect(CifraDaCopia.estaCifrada(cifrado))
        #expect(!CifraDaCopia.estaCifrada(original))
        #expect(cifrado.range(of: Data("categorias".utf8)) == nil)
    }

    @Test("Palavra-passe errada falha sem devolver nada")
    func errada() throws {
        let cifrado = try CifraDaCopia.cifrar(original, palavraPasse: "segredo", iteracoes: rapido)
        #expect(throws: CifraDaCopia.Erro.palavraPasseErrada) {
            try CifraDaCopia.decifrar(cifrado, palavraPasse: "Segredo")
        }
    }

    @Test("Dois ficheiros iguais cifrados duas vezes são diferentes (sal e nonce novos)")
    func sempreDiferente() throws {
        let a = try CifraDaCopia.cifrar(original, palavraPasse: "x1y2z3", iteracoes: rapido)
        let b = try CifraDaCopia.cifrar(original, palavraPasse: "x1y2z3", iteracoes: rapido)
        #expect(a != b)
    }

    @Test("Um byte alterado é detetado")
    func adulterado() throws {
        var cifrado = try CifraDaCopia.cifrar(original, palavraPasse: "segredo", iteracoes: rapido)
        cifrado[cifrado.count - 5] ^= 0xFF
        #expect(throws: CifraDaCopia.Erro.palavraPasseErrada) {
            try CifraDaCopia.decifrar(cifrado, palavraPasse: "segredo")
        }
    }

    @Test("Ficheiro truncado ou com iterações absurdas é inválido")
    func invalido() throws {
        let cifrado = try CifraDaCopia.cifrar(original, palavraPasse: "segredo", iteracoes: rapido)
        #expect(throws: CifraDaCopia.Erro.ficheiroInvalido) {
            try CifraDaCopia.decifrar(cifrado.prefix(20), palavraPasse: "segredo")
        }
        var absurdo = cifrado
        absurdo.replaceSubrange(24 ..< 28, with: [0xFF, 0xFF, 0xFF, 0xFF])
        #expect(throws: CifraDaCopia.Erro.ficheiroInvalido) {
            try CifraDaCopia.decifrar(absurdo, palavraPasse: "segredo")
        }
    }

    @Test("A palavra-passe com acentos dá o mesmo resultado em qualquer normalização")
    func unicode() throws {
        let cifrado = try CifraDaCopia.cifrar(original, palavraPasse: "caf\u{E9}", iteracoes: rapido)
        #expect(try CifraDaCopia.decifrar(cifrado, palavraPasse: "cafe\u{301}") == original)
    }
}

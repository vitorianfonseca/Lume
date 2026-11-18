import CommonCrypto
import CryptoKit
import Foundation

/// Protege uma cópia `.lume` com palavra-passe. O ficheiro cifrado é:
/// `LUMECIF1` (8 bytes) + sal (16) + iterações (4, big-endian) + caixa AES-GCM
/// (nonce + texto cifrado + etiqueta). A chave sai da palavra-passe por
/// PBKDF2-HMAC-SHA256; sem a palavra-passe certa, a etiqueta do GCM falha e
/// nada é lido. Não há recuperação: palavra-passe perdida = cópia perdida.
nonisolated enum CifraDaCopia {
    enum Erro: Swift.Error, Equatable {
        case palavraPasseErrada
        case ficheiroInvalido
    }

    static let marca = Data("LUMECIF1".utf8)
    static let iteracoesPorOmissao: UInt32 = 310_000
    private static let tamanhoDoSal = 16

    /// Verdadeiro se os bytes começam pela marca das cópias cifradas.
    static func estaCifrada(_ dados: Data) -> Bool {
        dados.starts(with: marca)
    }

    static func cifrar(_ dados: Data, palavraPasse: String, iteracoes: UInt32 = iteracoesPorOmissao) throws -> Data {
        var sal = Data(count: tamanhoDoSal)
        let estado = sal.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, tamanhoDoSal, $0.baseAddress!) }
        guard estado == errSecSuccess else { throw Erro.ficheiroInvalido }
        let chave = try derivarChave(palavraPasse, sal: sal, iteracoes: iteracoes)
        let caixa = try AES.GCM.seal(dados, using: chave, authenticating: marca)
        guard let combinado = caixa.combined else { throw Erro.ficheiroInvalido }

        var saida = marca
        saida.append(sal)
        withUnsafeBytes(of: iteracoes.bigEndian) { saida.append(contentsOf: $0) }
        saida.append(combinado)
        return saida
    }

    static func decifrar(_ dados: Data, palavraPasse: String) throws -> Data {
        let cabecalho = marca.count + tamanhoDoSal + 4
        guard estaCifrada(dados), dados.count > cabecalho + 28 else { throw Erro.ficheiroInvalido }
        let bytes = Array(dados)
        let sal = Data(bytes[marca.count ..< marca.count + tamanhoDoSal])
        let iteracoes = bytes[marca.count + tamanhoDoSal ..< cabecalho].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        // Um ficheiro adulterado não pode pedir milhões de voltas.
        guard (10_000...5_000_000).contains(iteracoes) else { throw Erro.ficheiroInvalido }
        let chave = try derivarChave(palavraPasse, sal: sal, iteracoes: iteracoes)
        do {
            let caixa = try AES.GCM.SealedBox(combined: Data(bytes[cabecalho...]))
            return try AES.GCM.open(caixa, using: chave, authenticating: marca)
        } catch {
            throw Erro.palavraPasseErrada
        }
    }

    private static func derivarChave(_ palavraPasse: String, sal: Data, iteracoes: UInt32) throws -> SymmetricKey {
        var chave = [UInt8](repeating: 0, count: 32)
        let senha = Array(palavraPasse.precomposedStringWithCanonicalMapping.utf8)
        let estado = sal.withUnsafeBytes { saltBuf in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                senha.map { Int8(bitPattern: $0) }, senha.count,
                saltBuf.bindMemory(to: UInt8.self).baseAddress!, sal.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), iteracoes,
                &chave, chave.count
            )
        }
        guard estado == kCCSuccess else { throw Erro.ficheiroInvalido }
        return SymmetricKey(data: chave)
    }
}

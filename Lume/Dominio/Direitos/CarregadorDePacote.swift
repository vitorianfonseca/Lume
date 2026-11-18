import Foundation

/// Lê o pacote de país. Um ficheiro em falta ou malformado nunca rebenta a
/// app: devolve o erro, e o Descobrir mostra que não carregou as regras.
nonisolated enum CarregadorDePacote {
    struct PacoteEmFalta: Error, CustomStringConvertible {
        var description: String { "O ficheiro do pacote não está na app." }
    }

    static func carregar(_ dados: Data) throws -> PacoteDePais {
        try JSONDecoder().decode(PacoteDePais.self, from: dados)
    }

    /// O pacote de Portugal em português, lido uma vez do bundle.
    static let portugal: Result<PacoteDePais, Error> = ler("PacotePT")

    /// O mesmo pacote com os textos em inglês (ids, regras e fontes iguais).
    static let portugalEmIngles: Result<PacoteDePais, Error> = ler("PacotePT.en")

    /// O pacote na língua em que a app está a ser mostrada: português em
    /// pt, inglês em tudo o resto.
    static var portugalNaLinguaDaApp: Result<PacoteDePais, Error> {
        LinguaDaApp.ePortugues ? portugal : portugalEmIngles
    }

    private static func ler(_ nome: String) -> Result<PacoteDePais, Error> {
        Result {
            guard let url = Bundle.main.url(forResource: nome, withExtension: "json") else { throw PacoteEmFalta() }
            return try carregar(try Data(contentsOf: url))
        }
    }
}

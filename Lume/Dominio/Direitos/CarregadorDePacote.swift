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

    /// O pacote de Portugal, lido uma vez do bundle.
    static let portugal: Result<PacoteDePais, Error> = Result {
        guard let url = Bundle.main.url(forResource: "PacotePT", withExtension: "json") else { throw PacoteEmFalta() }
        return try carregar(try Data(contentsOf: url))
    }
}

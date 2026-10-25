import Foundation

/// Uma resposta ao questionário do Descobrir. "Não sei" é uma resposta a
/// sério: o motor trata-a como desconhecida, nunca como "não".
nonisolated enum ValorDeResposta: Codable, Hashable, Sendable {
    case texto(String)
    case numero(Decimal)
    case booleano(Bool)
    case opcoes([String])
    case data(Date)
    case naoSei
}

/// As respostas da pessoa, por id de pergunta. Ficam só no iPhone (e no
/// iCloud dela, através do `PerfilFinanceiro`).
nonisolated struct Respostas: Codable, Hashable, Sendable {
    var valores: [String: ValorDeResposta] = [:]

    subscript(_ campo: String) -> ValorDeResposta? {
        get { valores[campo] }
        set { valores[campo] = newValue }
    }

    /// Junta os campos que se calculam a partir de outros — hoje, a idade
    /// em anos completos, a partir da data de nascimento.
    func comDerivados(hoje: Date, calendario: Calendar) -> Respostas {
        var copia = self
        if case .data(let nascimento) = valores["dataDeNascimento"] {
            let anos = calendario.dateComponents([.year], from: calendario.startOfDay(for: nascimento), to: calendario.startOfDay(for: hoje)).year ?? 0
            copia.valores["idade"] = .numero(Decimal(max(0, anos)))
        }
        return copia
    }
}

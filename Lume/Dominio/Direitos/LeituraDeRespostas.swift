import Foundation

nonisolated struct LinhaDeResposta: Hashable, Sendable {
    let pergunta: String
    let resposta: String
}

/// As respostas em texto simples, para o "Porque aparece" de cada direito
/// e para o "Responde a X para saber" dos que ficam em "Talvez".
nonisolated enum LeituraDeRespostas {
    /// Campos que o motor calcula a partir de outra pergunta.
    private static let derivados = ["idade": "dataDeNascimento"]

    static func legivel(_ valor: ValorDeResposta, pergunta: Pergunta?, calendario: Calendar) -> String {
        let localidade = FormatadorDeMoeda.localidade
        func opcao(_ id: String) -> String { pergunta?.opcoes.first { $0.id == id }?.texto ?? id }
        switch valor {
        case .texto(let id): return opcao(id)
        case .booleano(let valor): return valor ? String(localized: "Sim") : String(localized: "Não")
        case .numero(let numero): return numero.formatted(.number.locale(localidade))
        case .opcoes(let ids): return ids.isEmpty ? String(localized: "Nenhuma") : ids.map(opcao).joined(separator: ", ")
        case .data(let data):
            var estilo = Date.FormatStyle.dateTime.day().month(.abbreviated).year().locale(localidade)
            estilo.timeZone = calendario.timeZone
            return data.formatted(estilo)
        case .naoSei: return String(localized: "Não sei")
        }
    }

    /// As perguntas de que o direito depende, pela ordem do questionário.
    private static func perguntas(de direito: Direito, _ pacote: PacoteDePais) -> [Pergunta] {
        let campos = Set(direito.condicao.campos.map { derivados[$0] ?? $0 })
        return pacote.perguntas.filter { campos.contains($0.id) }
    }

    static func porqueAparece(_ direito: Direito, pacote: PacoteDePais, respostas: Respostas, calendario: Calendar) -> [LinhaDeResposta] {
        perguntas(de: direito, pacote).compactMap { pergunta in
            guard let valor = respostas[pergunta.id], valor != .naoSei else { return nil }
            return LinhaDeResposta(pergunta: pergunta.texto, resposta: legivel(valor, pergunta: pergunta, calendario: calendario))
        }
    }

    static func emFalta(_ direito: Direito, pacote: PacoteDePais, respostas: Respostas) -> [Pergunta] {
        perguntas(de: direito, pacote).filter { respostas[$0.id] == nil || respostas[$0.id] == .naoSei }
    }
}

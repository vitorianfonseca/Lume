import Foundation

/// O questionário adaptativo: cada resposta esconde os ramos que deixam de
/// se aplicar. Uma pergunta só aparece quando o seu `mostrarSe` é "sim" —
/// se depender de um "não sei", fica escondida.
nonisolated enum Questionario {
    static func visiveis(_ pacote: PacoteDePais, _ respostas: Respostas) -> [Pergunta] {
        pacote.perguntas.filter { pergunta in
            guard let condicao = pergunta.mostrarSe else { return true }
            return condicao.avaliar(respostas) == .sim
        }
    }

    static func seguinte(_ pacote: PacoteDePais, _ respostas: Respostas) -> Pergunta? {
        visiveis(pacote, respostas).first { respostas[$0.id] == nil }
    }

    static func progresso(_ pacote: PacoteDePais, _ respostas: Respostas) -> Double {
        let perguntas = visiveis(pacote, respostas)
        guard !perguntas.isEmpty else { return 1 }
        let respondidas = perguntas.filter { respostas[$0.id] != nil }.count
        return Double(respondidas) / Double(perguntas.count)
    }

    /// Os blocos pela ordem em que aparecem no pacote.
    static func blocos(_ pacote: PacoteDePais, _ respostas: Respostas) -> [(bloco: String, total: Int, respondidas: Int)] {
        var ordem: [String] = []
        var contagem: [String: (total: Int, respondidas: Int)] = [:]
        for pergunta in visiveis(pacote, respostas) {
            if contagem[pergunta.bloco] == nil { ordem.append(pergunta.bloco) }
            var atual = contagem[pergunta.bloco] ?? (0, 0)
            atual.total += 1
            if respostas[pergunta.id] != nil { atual.respondidas += 1 }
            contagem[pergunta.bloco] = atual
        }
        return ordem.map { ($0, contagem[$0]!.total, contagem[$0]!.respondidas) }
    }
}

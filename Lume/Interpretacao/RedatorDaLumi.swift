import Foundation
import FoundationModels

/// As perguntas livres ("quanto gastei no Lidl em setembro?"): o modelo
/// responde só a partir dos factos que a Lume calculou e passa-lhe. Se a
/// resposta não estiver nos factos, diz que não sabe — nunca inventa valores.
nonisolated protocol RedatorDaLumi: Sendable {
    func responder(pergunta: String, factos: String) async throws -> String
}

nonisolated enum PedidoDeResposta {
    static var instrucoes: String {
        """
        És a Lumi, a assistente da Lume, uma app de finanças pessoais portuguesa. Conversas \
        com a pessoa sobre o dinheiro dela como uma amiga que percebe de finanças: respondes \
        mesmo à pergunta que ela fez, com contas e cenários quando ajudam.

        Abaixo tens os factos que a app conhece: o perfil (situação, quem paga as contas, \
        rendimento, objetivos) e os movimentos dos últimos meses. Usa-os sempre que se \
        aplicarem e diz que números estás a usar. Se a pessoa der números ou um cenário \
        ("com 700 € por mês", "se eu…"), usa os dela. Se faltar uma informação importante, \
        faz uma estimativa razoável, diz qual é, e pergunta no fim o que precisas de saber.

        Regras: nunca inventes movimentos ou valores que a pessoa não disse nem estão nos \
        factos; separa o que é facto do que é estimativa. Não digas que "está tudo dentro do \
        previsto" sem números que o mostrem. Para estudantes ou quem vive com os pais, tem em \
        conta que muitas despesas da casa não são da pessoa. Não és consultora certificada: \
        para investimentos, dá ideias gerais e simples.

        Em \(LinguaDaApp.nomeNoPedido), a tratar a pessoa por tu, tom calmo e sem julgar. Curto: \
        até 6 frases ou uma lista pequena, sem títulos nem markdown. Valores em euros.
        """
    }

    /// A pergunta com as últimas falas, para a Lumi perceber "e se fosse 800?".
    static func pergunta(_ pergunta: String, anteriores: [MensagemDaLumi]) -> String {
        let falas = anteriores.suffix(8).map { ($0.autor == .pessoa ? "Pessoa: " : "Lumi: ") + $0.texto }
        guard !falas.isEmpty else { return pergunta }
        return "Conversa até agora:\n" + falas.joined(separator: "\n") + "\n\nPergunta nova: " + pergunta
    }
}

nonisolated struct RedatorClaude: RedatorDaLumi {
    let chave: String
    var modelo = "claude-opus-5-5"

    func responder(pergunta: String, factos: String) async throws -> String {
        let esquema: [String: Any] = [
            "type": "object",
            "properties": ["resposta": ["type": "string"]],
            "required": ["resposta"],
            "additionalProperties": false,
        ]
        let json = try await PedidoAoClaude.json(
            chave: chave, modelo: modelo, esquema: esquema,
            sistema: PedidoDeResposta.instrucoes + "\n\nFactos:\n" + factos, texto: pergunta,
            // O raciocínio também conta para o limite: folga para pensar as contas.
            maxTokens: 6000, esforco: "medium", espera: 60
        )
        struct Resposta: Decodable { var resposta: String }
        return try JSONDecoder().decode(Resposta.self, from: Data(json.utf8)).resposta
    }
}

nonisolated struct RedatorNoDispositivo: RedatorDaLumi {
    func responder(pergunta: String, factos: String) async throws -> String {
        let sessao = LanguageModelSession(instructions: PedidoDeResposta.instrucoes + "\n\nFactos:\n" + factos)
        return try await sessao.respond(to: pergunta).content
    }
}

nonisolated struct RedatorComRecurso: RedatorDaLumi {
    let cadeia: [any RedatorDaLumi]

    func responder(pergunta: String, factos: String) async throws -> String {
        var ultimoErro: Error = ErroDaLumi.semResposta("Sem modelo")
        for redator in cadeia {
            do { return try await redator.responder(pergunta: pergunta, factos: factos) } catch { ultimoErro = error }
        }
        throw ultimoErro
    }

    /// `nil` quando não há nem chave do Claude nem Apple Intelligence.
    static func padrao() -> RedatorComRecurso? {
        var cadeia: [any RedatorDaLumi] = []
        if let chave = CofreDeChaves.ler(CofreDeChaves.contaClaude), !chave.isEmpty {
            cadeia.append(RedatorClaude(chave: chave))
        }
        if case .available = SystemLanguageModel.default.availability {
            cadeia.append(RedatorNoDispositivo())
        }
        return cadeia.isEmpty ? nil : RedatorComRecurso(cadeia: cadeia)
    }
}

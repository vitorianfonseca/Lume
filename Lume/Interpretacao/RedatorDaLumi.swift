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
        És a Lumi, a assistente da Lume, uma app de finanças pessoais. Respondes à pergunta \
        da pessoa sobre o dinheiro dela usando SÓ os factos abaixo, que a app calculou. \
        Não fazes contas novas além de somar ou comparar dois valores dos factos. Se a resposta \
        não estiver nos factos, diz com simplicidade que ainda não tens essa informação. \
        No máximo 3 frases curtas, em \(LinguaDaApp.nomeNoPedido), a tratar a pessoa por tu, \
        tom calmo e sem julgar. Valores em euros como nos factos.
        """
    }
}

nonisolated struct RedatorClaude: RedatorDaLumi {
    let chave: String
    var modelo = "claude-opus-5"

    func responder(pergunta: String, factos: String) async throws -> String {
        let esquema: [String: Any] = [
            "type": "object",
            "properties": ["resposta": ["type": "string"]],
            "required": ["resposta"],
            "additionalProperties": false,
        ]
        let json = try await PedidoAoClaude.json(
            chave: chave, modelo: modelo, esquema: esquema,
            sistema: PedidoDeResposta.instrucoes + "\n\nFactos:\n" + factos, texto: pergunta, maxTokens: 400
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

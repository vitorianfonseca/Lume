import Foundation
import FoundationModels

/// Uma carta, fatura ou contrato explicado em português simples.
nonisolated struct Explicacao: Equatable, Sendable {
    var tipo: String
    var resumo: String
    var oQueFazer: [String]
    var prazo: String?
    var valor: Decimal?
}

/// O que o modelo devolve: só texto. O valor é lido em Swift.
@Generable(description: "A explicação simples de um documento, na língua pedida nas instruções")
nonisolated struct ExplicacaoGerada: Decodable, Sendable {
    @Guide(description: "Que documento é, em poucas palavras. Ex.: 'Carta das Finanças', 'Fatura da luz', 'Contrato de telemóvel'.")
    var tipo: String

    @Guide(description: "O que o documento diz, em duas ou três frases simples, sem jargão.")
    var resumo: String

    @Guide(description: "Os passos que a pessoa deve dar, curtos e concretos. Lista vazia se não houver nada a fazer.")
    var oQueFazer: [String]

    @Guide(description: "O prazo mencionado, tal como está escrito, ou texto vazio se não houver.")
    var prazo: String

    @Guide(description: "O valor principal a pagar ou a receber, só dígitos e vírgula decimal, ou texto vazio.")
    var valor: String

    init(tipo: String, resumo: String, oQueFazer: [String], prazo: String, valor: String) {
        self.tipo = tipo
        self.resumo = resumo
        self.oQueFazer = oQueFazer
        self.prazo = prazo
        self.valor = valor
    }
}

/// "Explica-me isto": o texto vem do Vision (no iPhone) e a explicação do
/// Apple Intelligence — ou do Claude, só se a pessoa tocar nisso.
nonisolated enum ExplicadorDeDocumentos {
    static let maximoDePassos = 5

    private static var instrucoes: String { """
        Explicas documentos (cartas, faturas, contratos, avisos) a quem não \
        percebe de finanças, em \(LinguaDaApp.nomeNoPedido), com frases curtas. \
        Não dás aconselhamento: dizes o que o documento diz e o que pede. \
        Não inventes valores nem prazos que não estejam no texto.
        """ }

    /// Conversões e limites determinísticos — iguais para os dois modelos.
    static func validar(_ gerada: ExplicacaoGerada) -> Explicacao? {
        let resumo = gerada.resumo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !resumo.isEmpty else { return nil }
        let passos = gerada.oQueFazer
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let prazo = gerada.prazo.trimmingCharacters(in: .whitespacesAndNewlines)
        return Explicacao(
            tipo: gerada.tipo.trimmingCharacters(in: .whitespacesAndNewlines),
            resumo: resumo,
            oQueFazer: Array(passos.prefix(maximoDePassos)),
            prazo: prazo.isEmpty ? nil : prazo,
            valor: valor(gerada.valor)
        )
    }

    /// "1 234,50", "1.234,50" ou "1234.50" → 1234.50; vazio ou zero → nil.
    static func valor(_ texto: String) -> Decimal? {
        var limpo = texto.filter { !$0.isWhitespace && $0 != "€" }
        if limpo.contains(",") {
            limpo = limpo.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if limpo.wholeMatch(of: /\d{1,3}(\.\d{3})+/) != nil {
            // "1.234" à portuguesa: o ponto separa os milhares.
            limpo = limpo.replacingOccurrences(of: ".", with: "")
        }
        guard let valor = Decimal(string: limpo, locale: Locale(identifier: "en_US_POSIX")), valor > 0 else { return nil }
        return valor
    }

    static var noDispositivoDisponivel: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    static func explicarNoDispositivo(texto: String) async throws -> Explicacao {
        let sessao = LanguageModelSession(instructions: instrucoes)
        let gerada: ExplicacaoGerada
        do {
            gerada = try await sessao.respond(to: texto, generating: ExplicacaoGerada.self).content
        } catch {
            throw ErroDeInterpretacao.falhaDoModelo(String(describing: error))
        }
        guard let explicacao = validar(gerada) else { throw ErroDeInterpretacao.falhaDoModelo("Explicação vazia") }
        return explicacao
    }

    private struct Resposta: Decodable {
        struct Bloco: Decodable {
            let type: String
            let text: String?
        }
        let content: [Bloco]
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case content
            case stopReason = "stop_reason"
        }
    }

    static func explicarComClaude(texto documento: String, chave: String) async throws -> Explicacao {
        let textoSimples: [String: Any] = ["type": "string"]
        let corpo: [String: Any] = [
            "model": InterpretadorClaude(chave: chave).modelo,
            "max_tokens": 2048,
            "output_config": [
                "effort": "low",
                "format": [
                    "type": "json_schema",
                    "schema": [
                        "type": "object",
                        "properties": [
                            "tipo": textoSimples,
                            "resumo": textoSimples,
                            "oQueFazer": ["type": "array", "items": textoSimples],
                            "prazo": textoSimples,
                            "valor": ["type": "string", "description": "Só dígitos e vírgula decimal, ou texto vazio."],
                        ],
                        "required": ["tipo", "resumo", "oQueFazer", "prazo", "valor"],
                        "additionalProperties": false,
                    ],
                ],
            ],
            "system": instrucoes,
            "messages": [["role": "user", "content": documento]],
        ]

        var pedido = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        pedido.httpMethod = "POST"
        pedido.setValue("application/json", forHTTPHeaderField: "content-type")
        try await AcessoAoClaude.autenticar(&pedido, chave: chave)
        pedido.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        pedido.httpBody = try JSONSerialization.data(withJSONObject: corpo)

        let dados: Data
        let resposta: URLResponse
        do {
            (dados, resposta) = try await URLSession.shared.data(for: pedido)
        } catch {
            throw ErroDeInterpretacao.falhaDoModelo(String(describing: error))
        }
        guard let http = resposta as? HTTPURLResponse, http.statusCode == 200 else {
            let codigo = (resposta as? HTTPURLResponse)?.statusCode ?? 0
            throw ErroDeInterpretacao.falhaDoModelo("HTTP \(codigo) da API da Anthropic")
        }
        guard let corpoDaResposta = try? JSONDecoder().decode(Resposta.self, from: dados),
              corpoDaResposta.stopReason != "refusal",
              let json = corpoDaResposta.content.first(where: { $0.type == "text" })?.text,
              let gerada = try? JSONDecoder().decode(ExplicacaoGerada.self, from: Data(json.utf8)),
              let explicacao = validar(gerada) else {
            throw ErroDeInterpretacao.falhaDoModelo("Resposta inesperada do Claude")
        }
        return explicacao
    }
}

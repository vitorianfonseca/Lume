import Foundation
import StoreKit

/// Como a Lume chega ao Claude. Duas vias, por esta ordem:
/// 1. a chave da Anthropic que a pessoa guardou (fala direto com a Anthropic);
/// 2. o Lume Plus: o servidor da Lumi (`servidor/lumi`) confirma a assinatura
///    e fala com a Anthropic por ela, por isso não é preciso chave nenhuma.
///
/// Os pedidos continuam a levar um `chave: String`. Na via do Plus, esse texto é
/// `marcaDoPlus`, e `autenticar` troca o destino e a autenticação.
nonisolated enum AcessoAoClaude {
    static let marcaDoPlus = "lume-plus"
    /// Escrito por `LojaDaLume` quando uma assinatura verificada está ativa.
    static let plusAtivoNoServidor = "plusAtivoParaOServidor"

    /// A chave a usar agora, ou `nil` se o Claude não está disponível.
    static func chave(
        guardada: String? = CofreDeChaves.ler(CofreDeChaves.contaClaude),
        servidor: URL? = LigacoesDaLume.servidorDaLumi,
        plusAtivo: Bool = UserDefaults.standard.bool(forKey: plusAtivoNoServidor)
    ) -> String? {
        let propria = guardada?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !propria.isEmpty { return propria }
        return servidor != nil && plusAtivo ? marcaDoPlus : nil
    }

    static var disponivel: Bool { chave() != nil }

    enum Erro: Swift.Error { case semAssinatura }

    /// Põe no pedido o destino e a autenticação certos para esta chave.
    static func autenticar(_ pedido: inout URLRequest, chave: String, servidor: URL? = LigacoesDaLume.servidorDaLumi) async throws {
        guard chave == marcaDoPlus else {
            pedido.setValue(chave, forHTTPHeaderField: "x-api-key")
            return
        }
        guard let servidor, let transacao = await transacaoAssinada() else { throw Erro.semAssinatura }
        pedido.url = servidor.appendingPathComponent("v1/messages")
        pedido.setValue("Bearer \(transacao)", forHTTPHeaderField: "Authorization")
    }

    /// A transação assinada pela Apple da assinatura mais longa ainda ativa.
    private static func transacaoAssinada() async -> String? {
        var melhor: (expira: Date, jws: String)?
        for await resultado in Transaction.currentEntitlements {
            guard case .verified(let t) = resultado, LumePlus.produtos.contains(t.productID),
                  t.revocationDate == nil, let expira = t.expirationDate, expira > .now else { continue }
            if melhor == nil || expira > melhor!.expira { melhor = (expira, resultado.jwsRepresentation) }
        }
        return melhor?.jws
    }
}

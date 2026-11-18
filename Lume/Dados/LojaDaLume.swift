import Foundation
import Observation
import StoreKit

/// As assinaturas do Lume Plus, com o StoreKit 2: os produtos, as compras
/// verificadas e as renovações que chegam com a app fechada.
@MainActor
@Observable
final class LojaDaLume {
    static let partilhada = LojaDaLume()

    private(set) var produtos: [Product] = []
    private(set) var comprados: Set<String> = []
    private(set) var aCarregar = false
    private(set) var aComprar = false
    /// Se esta conta ainda pode usar a semana grátis (quem já a usou não pode).
    private(set) var elegivelParaOferta = false
    /// Já se leram as compras desta conta pelo menos uma vez — antes disso,
    /// `temPlus` é falso para toda a gente e não se deve tirar nada a ninguém.
    private(set) var comprasLidas = false
    var erro: String?

    private var aOuvir = false

    var temPlus: Bool {
        #if DEBUG
        if CommandLine.arguments.contains("-plus") { return true }
        #endif
        if LumePlus.estaInstalacaoEDeProgramador { return true }
        return LumePlus.temPlus(comprados: comprados)
    }

    func pode(_ funcionalidade: LumePlus.Funcionalidade) -> Bool {
        !LumePlus.precisaDePlus(funcionalidade) || temPlus
    }

    var mensal: Product? { produtos.first { $0.id == LumePlus.mensal } }
    var anual: Product? { produtos.first { $0.id == LumePlus.anual } }

    func comecar() async {
        if !aOuvir {
            aOuvir = true
            Task { [weak self] in
                for await resultado in Transaction.updates {
                    guard let self else { return }
                    if case .verified(let transacao) = resultado { await transacao.finish() }
                    await self.atualizarComprados()
                }
            }
        }
        await carregarProdutos()
        await atualizarComprados()
    }

    func carregarProdutos() async {
        guard produtos.isEmpty, !aCarregar else { return }
        aCarregar = true
        defer { aCarregar = false }
        do {
            produtos = try await Product.products(for: LumePlus.produtos)
                .sorted { $0.price > $1.price }
            elegivelParaOferta = await produtos.first?.subscription?.isEligibleForIntroOffer ?? false
        } catch {
            erro = String(localized: "Não foi possível falar com a App Store. Tenta de novo daqui a pouco.")
        }
    }

    func atualizarComprados() async {
        var ativos: Set<String> = []
        for await resultado in Transaction.currentEntitlements {
            guard case .verified(let transacao) = resultado, transacao.revocationDate == nil else { continue }
            if let expira = transacao.expirationDate, expira < .now { continue }
            ativos.insert(transacao.productID)
        }
        comprados = ativos
        comprasLidas = true
        UserDefaults.standard.set(LumePlus.temPlus(comprados: ativos), forKey: AcessoAoClaude.plusAtivoNoServidor)
        if let subscricao = produtos.first?.subscription {
            elegivelParaOferta = await subscricao.isEligibleForIntroOffer
        }
    }

    /// Devolve verdadeiro quando a compra ficou feita.
    @discardableResult
    func comprar(_ produto: Product) async -> Bool {
        aComprar = true
        erro = nil
        defer { aComprar = false }
        do {
            switch try await produto.purchase() {
            case .success(let verificacao):
                guard case .verified(let transacao) = verificacao else {
                    erro = String(localized: "A App Store não conseguiu confirmar a compra.")
                    return false
                }
                await transacao.finish()
                await atualizarComprados()
                return true
            case .pending:
                erro = String(localized: "A compra está à espera de aprovação. O Plus fica ativo assim que for aprovada.")
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            erro = String(localized: "A compra não foi feita. Tenta de novo.")
            return false
        }
    }

    func restaurar() async {
        erro = nil
        do {
            try await AppStore.sync()
            await atualizarComprados()
            if !temPlus { erro = String(localized: "Não encontrámos nenhuma assinatura nesta conta Apple.") }
        } catch {
            erro = String(localized: "Não foi possível restaurar. Confirma a ligação e tenta de novo.")
        }
    }
}

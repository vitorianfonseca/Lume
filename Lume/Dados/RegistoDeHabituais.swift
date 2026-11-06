import Foundation
import SwiftData
import WidgetKit

/// As compras habituais ligadas aos dados: calcular a partir dos
/// movimentos, registar uma com um toque e deixá-las no App Group para o
/// widget mostrar.
@MainActor
enum RegistoDeHabituais {
    static let chaveDoWidget = "comprasHabituais"

    static func calcular(_ transacoes: [Transacao], hoje: Date = .now) -> [ComprasHabituais.Habitual] {
        ComprasHabituais.calcular(transacoes.map { transacao in
            ComprasHabituais.Registo(
                titulo: transacao.loja ?? transacao.descricao,
                descricao: transacao.descricao,
                loja: transacao.loja,
                valor: transacao.valor,
                tipo: transacao.tipo,
                nomeDaCategoria: transacao.categoria?.nome,
                data: transacao.data,
                eContaFixa: transacao.recorrente != nil
            )
        }, hoje: hoje)
    }

    /// Regista já, com a data de agora, na conta da última vez que foi
    /// feita (ou na principal).
    @discardableResult
    static func registar(_ habitual: ComprasHabituais.Habitual, em contexto: ModelContext) -> Transacao {
        let categorias = (try? contexto.fetch(FetchDescriptor<Categoria>())) ?? []
        let contas = (try? contexto.fetch(FetchDescriptor<Conta>())) ?? []
        let anteriores = (try? contexto.fetch(FetchDescriptor<Transacao>(sortBy: [SortDescriptor(\.data, order: .reverse)]))) ?? []
        let ultima = anteriores.first {
            ComprasHabituais.chave(titulo: $0.loja ?? $0.descricao, valor: $0.valor, tipo: $0.tipo) == habitual.chave
        }
        let transacao = Transacao(
            valor: habitual.valor,
            tipo: habitual.tipo,
            descricao: habitual.descricao,
            loja: habitual.loja,
            data: .now,
            categoria: categorias.first { $0.nome == habitual.nomeDaCategoria },
            conta: ultima?.conta ?? contas.first(where: \.principal) ?? contas.first,
            origem: .manual
        )
        contexto.insert(transacao)
        try? contexto.save()
        return transacao
    }

    /// Pela chave que o widget envia em lume://habitual?chave=…; só regista
    /// o que é mesmo uma compra habitual desta pessoa, para uma ligação de
    /// fora nunca conseguir inventar um movimento.
    static func registar(chave: String, em contexto: ModelContext) -> Transacao? {
        let transacoes = (try? contexto.fetch(FetchDescriptor<Transacao>())) ?? []
        guard let habitual = calcular(transacoes).first(where: { $0.chave == chave }) else { return nil }
        return registar(habitual, em: contexto)
    }

    /// O widget só lê: título, valor e chave de cada uma.
    static func publicar(_ habituais: [ComprasHabituais.Habitual]) {
        guard let defaults = UserDefaults(suiteName: PartilhaComWidget.grupo),
              let dados = try? JSONEncoder().encode(habituais) else { return }
        guard defaults.data(forKey: chaveDoWidget) != dados else { return }
        defaults.set(dados, forKey: chaveDoWidget)
        WidgetCenter.shared.reloadTimelines(ofKind: "LumeHabituais")
    }
}

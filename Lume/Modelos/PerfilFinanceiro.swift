import Foundation
import SwiftData

/// As respostas ao questionário do Descobrir. Há só um perfil; fica no
/// iPhone e no iCloud da pessoa, nunca num servidor da Lume.
@Model
final class PerfilFinanceiro {
    var id: UUID = UUID()
    /// `Respostas` em JSON — o CloudKit não guarda dicionários de enums.
    var respostasJSON: Data = Data()
    var atualizadoEm: Date = Date.now
    /// Os direitos que a pessoa já viu, para o "Para ti" só mostrar novidades.
    var direitosVistos: [String] = []

    init() {}

    var respostas: Respostas {
        get { (try? JSONDecoder().decode(Respostas.self, from: respostasJSON)) ?? Respostas() }
        set {
            respostasJSON = (try? JSONEncoder().encode(newValue)) ?? Data()
            atualizadoEm = .now
        }
    }

    /// O perfil da pessoa, criado na primeira vez que é preciso.
    static func atual(em contexto: ModelContext) -> PerfilFinanceiro {
        var pedido = FetchDescriptor<PerfilFinanceiro>(sortBy: [SortDescriptor(\.atualizadoEm, order: .reverse)])
        pedido.fetchLimit = 1
        if let existente = try? contexto.fetch(pedido).first { return existente }
        let novo = PerfilFinanceiro()
        contexto.insert(novo)
        return novo
    }
}

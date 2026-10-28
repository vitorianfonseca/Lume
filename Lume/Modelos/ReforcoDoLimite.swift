import Foundation
import SwiftData

/// Dinheiro extra posto numa categoria só para um mês (ex.: os 10 € que
/// entraram a meio do mês). O `Categoria.orcamentoMensal` continua a ser o
/// limite base da divisão do início do mês; o limite de um mês é a base
/// mais os reforços desse mês.
@Model
final class ReforcoDoLimite {
    /// Estável entre dispositivos — usado na cópia de segurança para ligar relações.
    var id: UUID = UUID()
    var ano: Int = 0
    var mes: Int = 0
    var valor: Decimal = Decimal.zero
    /// "Dinheiro extra de 10 €", para se perceber depois de onde veio.
    var motivo: String?
    var criadoEm: Date = Date.now

    var categoria: Categoria?

    init(ano: Int, mes: Int, valor: Decimal, motivo: String? = nil, criadoEm: Date = .now, categoria: Categoria? = nil) {
        self.id = UUID()
        self.ano = ano
        self.mes = mes
        self.valor = valor
        self.motivo = motivo
        self.criadoEm = criadoEm
        self.categoria = categoria
    }
}

extension ReforcoDoLimite {
    /// Uma nova divisão do mês já conta com o dinheiro que entrou: os reforços
    /// desse mês saem, para não contarem duas vezes.
    @MainActor
    static func apagarDoMes(ano: Int, mes: Int, em contexto: ModelContext) {
        let doMes = ((try? contexto.fetch(FetchDescriptor<ReforcoDoLimite>())) ?? []).filter { $0.ano == ano && $0.mes == mes }
        doMes.forEach(contexto.delete)
        try? contexto.save()
    }
}

/// A conta do limite de um mês, sem SwiftData, para se testar sozinha.
nonisolated enum LimiteDoMes {
    static func efetivo(base: Decimal?, reforcos: [(ano: Int, mes: Int, valor: Decimal)], ano: Int, mes: Int) -> Decimal? {
        let doMes = reforcos.filter { $0.ano == ano && $0.mes == mes }
        guard base != nil || !doMes.isEmpty else { return nil }
        return doMes.reduce(base ?? .zero) { $0 + $1.valor }
    }
}

extension Categoria {
    /// O limite deste mês: a base mais o dinheiro extra posto só neste mês.
    func limite(ano: Int, mes: Int) -> Decimal? {
        LimiteDoMes.efetivo(
            base: orcamentoMensal,
            reforcos: (reforcosDoLimite ?? []).map { (ano: $0.ano, mes: $0.mes, valor: $0.valor) },
            ano: ano, mes: mes
        )
    }

    func limite(em data: Date, calendario: Calendar = .current) -> Decimal? {
        limite(ano: calendario.component(.year, from: data), mes: calendario.component(.month, from: data))
    }
}

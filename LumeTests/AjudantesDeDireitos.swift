import Foundation
@testable import Lume

/// Calendário e atalhos partilhados pelos testes do Descobrir — sempre em
/// Europe/Lisbon, como os restantes testes da Lume.
enum AjudantesDeDireitos {
    static let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()

    static func data(_ ano: Int, _ mes: Int, _ dia: Int) -> Date {
        calendario.date(from: DateComponents(year: ano, month: mes, day: dia, hour: 12))!
    }

    static func dec(_ texto: String) -> Decimal {
        Decimal(string: texto, locale: Locale(identifier: "en_US_POSIX"))!
    }

    static func condicao(_ json: String) throws -> Condicao {
        try JSONDecoder().decode(Condicao.self, from: Data(json.utf8))
    }
}

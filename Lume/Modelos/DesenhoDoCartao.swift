import Foundation

/// O desenho do cartão de uma conta — os dez cartões metálicos da Lume
/// (imagens em Assets, "Cartao-…"). Guardado como texto na conta, para
/// sincronizar e entrar na cópia de segurança sem migrações.
nonisolated enum DesenhoDoCartao: String, CaseIterable, Identifiable, Sendable {
    case dourado, platina, titanioPreto, rosaDourado, azulMarinho
    case cobre, esmeralda, perola, bronze, grafite

    var id: String { rawValue }

    var imagem: String { "Cartao-\(rawValue)" }

    var nome: String {
        switch self {
        case .dourado: String(localized: "Ouro")
        case .platina: String(localized: "Platina")
        case .titanioPreto: String(localized: "Titânio preto")
        case .rosaDourado: String(localized: "Ouro rosa")
        case .azulMarinho: String(localized: "Azul-marinho")
        case .cobre: String(localized: "Cobre")
        case .esmeralda: String(localized: "Esmeralda")
        case .perola: String(localized: "Pérola")
        case .bronze: String(localized: "Bronze")
        case .grafite: String(localized: "Grafite")
        }
    }

    /// Para contas sem desenho escolhido (as que já existiam): a principal
    /// fica com o ouro; as outras, um desenho estável pelo nome.
    static func predefinido(nome: String, principal: Bool) -> DesenhoDoCartao {
        if principal { return .dourado }
        let outros = allCases.filter { $0 != .dourado }
        let semente = nome.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return outros[semente % outros.count]
    }

    /// Para uma conta nova: o primeiro desenho que ainda ninguém usa.
    static func sugestao(emUso: [DesenhoDoCartao]) -> DesenhoDoCartao {
        allCases.first { !emUso.contains($0) } ?? .platina
    }
}

import Foundation

/// As frases de exemplo tocáveis do ecrã Registar. Mostram o que a Lume já
/// percebe: um valor com cêntimos, um dia da semana, "ontem" e uma receita.
/// Na língua da app, e todas têm de ser percebidas pelo
/// `InterpretadorPorRegras` (há um teste que o confirma em pt-PT e em inglês).
nonisolated enum ExemplosDeRegisto {
    static func textos(em bundle: Bundle = .main) -> [String] {
        [
            String(localized: "café 1,20", bundle: bundle, comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
            String(localized: "jantar sexta 20", bundle: bundle, comment: "Exemplo tocável com um dia da semana: tem de ser percebido pelo InterpretadorPorRegras"),
            String(localized: "Uber 8,40 ontem", bundle: bundle, comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
            String(localized: "Recebi 1450 de salário", bundle: bundle, comment: "Exemplo tocável: tem de ser percebido pelo InterpretadorPorRegras"),
        ]
    }
}

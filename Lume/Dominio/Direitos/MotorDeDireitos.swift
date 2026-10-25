import Foundation

nonisolated struct ResultadoDeDireito: Identifiable, Hashable, Sendable {
    let direito: Direito
    var passoEmFalta: String?
    var aRever = false

    var id: String { direito.id }
}

nonisolated struct ResultadoDosDireitos: Sendable {
    var temDireito: [ResultadoDeDireito] = []
    var quase: [ResultadoDeDireito] = []
    var talvez: [ResultadoDeDireito] = []
    var futuro: [ResultadoDeDireito] = []

    /// A soma, num ano, do máximo estimado de tudo aquilo a que tens direito.
    var valorEstimadoMaximo: Decimal {
        temDireito.reduce(Decimal.zero) { $0 + ($1.direito.estimativa?.maximoAnual ?? 0) }
    }
}

/// Recebe o pacote e as respostas, devolve os direitos em quatro listas.
/// Swift puro e determinístico: a IA nunca decide a que tens direito.
nonisolated enum MotorDeDireitos {
    static func avaliar(_ pacote: PacoteDePais, respostas: Respostas, hoje: Date, calendario: Calendar) -> ResultadoDosDireitos {
        let completas = respostas.comDerivados(hoje: hoje, calendario: calendario)
        var resultado = ResultadoDosDireitos()

        for direito in pacote.visiveis(pacote.direitos) {
            let aRever = direito.aRever(hoje: hoje, calendario: calendario)
            switch direito.condicao.avaliar(completas) {
            case .sim:
                resultado.temDireito.append(ResultadoDeDireito(direito: direito, aRever: aRever))
            case .desconhecido:
                resultado.talvez.append(ResultadoDeDireito(direito: direito, aRever: aRever))
            case .nao:
                if let quase = direito.quase.first(where: { $0.condicao.avaliar(completas) == .sim }) {
                    resultado.quase.append(ResultadoDeDireito(direito: direito, passoEmFalta: quase.passoEmFalta, aRever: aRever))
                } else if direito.futuro?.avaliar(completas) == .sim {
                    resultado.futuro.append(ResultadoDeDireito(direito: direito, passoEmFalta: direito.futuroTexto, aRever: aRever))
                }
            }
        }
        return resultado
    }
}

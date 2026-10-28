import Foundation

/// Uma mensagem da conversa com a Lumi: texto curto, cartões com números e
/// ações, e sugestões para continuar. `Codable` para o histórico local.
nonisolated struct MensagemDaLumi: Codable, Identifiable, Equatable, Sendable {
    enum Autor: String, Codable, Sendable {
        case pessoa, lumi
    }

    var id: UUID
    var autor: Autor
    var texto: String
    var cartoes: [CartaoDaLumi]
    var sugestoes: [String]
    var data: Date

    init(id: UUID = UUID(), autor: Autor, texto: String, cartoes: [CartaoDaLumi] = [], sugestoes: [String] = [], data: Date = .now) {
        self.id = id
        self.autor = autor
        self.texto = texto
        self.cartoes = cartoes
        self.sugestoes = sugestoes
        self.data = data
    }
}

/// O estado de um cartão com ação: ainda por decidir, feito ou recusado.
nonisolated enum EstadoDoCartao: String, Codable, Sendable {
    case proposta, feito, recusado
}

nonisolated enum CartaoDaLumi: Codable, Equatable, Sendable {
    case gastos(AnaliseDaLumi.ResumoDeGastos)
    case poupancas([AnaliseDaLumi.SinalDePoupanca])
    case subscricao(AnaliseDaLumi.VeredictoDeSubscricao, estado: EstadoDoCartao)
    case cancelar(id: UUID, nome: String, porAno: Decimal, pagina: URL?, texto: String, estado: EstadoDoCartao)
    /// `ano`/`mes`: o mês para que foi feita a proposta — noutro mês já não se aplica.
    case repartir(valor: Decimal, partes: [RepartidorDeExtra.Parte], ano: Int, mes: Int, estado: EstadoDoCartao)
    case abrirQuestionario
    /// Documentos encontrados no banco de documentos (sem o texto lido).
    case documentos([FichaDeDocumento])
    /// Abrir o banco de documentos (para digitalizar ou ver tudo).
    case abrirDocumentos
    case plus
}

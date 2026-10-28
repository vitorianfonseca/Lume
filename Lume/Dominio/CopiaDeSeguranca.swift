import Foundation

/// O formato do ficheiro `.lume`: um retrato de todos os dados, em JSON,
/// sem SwiftData aqui — só tipos simples e `Codable`, para serem fáceis de
/// testar e de ler por outra ferramenta no futuro, se for preciso.
///
/// As relações entre modelos (ex. uma transação e a sua categoria) são
/// guardadas pelo `id` estável de cada modelo, nunca pelo identificador
/// interno do SwiftData — esse muda a cada instalação.
nonisolated struct CopiaDeSeguranca: Codable {
    static let versaoAtual = 1

    var versao: Int = Self.versaoAtual
    var criadaEm: Date = .now

    var categorias: [CategoriaDTO] = []
    var contas: [ContaDTO] = []
    var transacoes: [TransacaoDTO] = []
    var metas: [MetaDTO] = []
    var reforcosDeMeta: [ReforcoDaMetaDTO] = []
    var recorrentes: [RecorrenteDTO] = []
    var definicoesDoMes: [DefinicoesDoMesDTO] = []
    var consultasDeCompra: [ConsultaDeCompraDTO] = []
    var cartoesDaCarteira: [CartaoDaCarteiraDTO] = []
    var sugestoesIgnoradas: [SugestaoDeRecorrenteIgnoradaDTO] = []
    var garantias: [GarantiaDTO] = []
    // Opcionais: as cópias feitas antes do Descobrir não os têm.
    var perfis: [PerfilFinanceiroDTO]?
    var verificacoes: [EstadoDeVerificacaoDTO]?
    var dividas: [DividaDTO]?
    // Opcional: as cópias feitas antes da Lumi não o têm.
    var reforcosDoLimite: [ReforcoDoLimiteDTO]?
    // Opcional: as cópias feitas antes do banco de documentos não o têm.
    var documentos: [DocumentoDTO]?
    var pastasDeDocumentos: [PastaDeDocumentosDTO]?
}

nonisolated struct CategoriaDTO: Codable {
    var id: UUID
    var nome: String
    var simbolo: String
    var corHex: String
    var orcamentoMensal: Decimal?
    var ordem: Int
    var deducaoRaw: String?
}

nonisolated struct ContaDTO: Codable {
    var id: UUID
    var nome: String
    var tipoRaw: String
    var saldoInicial: Decimal
    var principal: Bool
    /// Opcional: as cópias antigas não o têm.
    var desenho: String?
}

nonisolated struct TransacaoDTO: Codable {
    var id: UUID
    var valor: Decimal
    var tipoRaw: String
    var descricao: String
    var loja: String?
    var data: Date
    var nota: String?
    var fotoDoTalao: Data?
    var criadaEm: Date
    var origemRaw: String
    var categoriaId: UUID?
    var contaId: UUID?
    var recorrenteId: UUID?
}

nonisolated struct MetaDTO: Codable {
    var id: UUID
    var nome: String
    var descricao: String?
    var valorAlvo: Decimal
    var valorPoupado: Decimal
    var dataLimite: Date?
    var simbolo: String
}

nonisolated struct ReforcoDaMetaDTO: Codable {
    var id: UUID
    var valor: Decimal
    var data: Date
    var metaId: UUID?
}

nonisolated struct DocumentoDTO: Codable {
    var id: UUID
    var titulo: String
    var tipoRaw: String
    var entidade: String
    var data: Date?
    var valor: Decimal?
    var texto: String
    var nota: String
    var paginas: Int
    var pdf: Data?
    var miniatura: Data?
    var criadoEm: Date
    var pastaID: UUID?
}

nonisolated struct PastaDeDocumentosDTO: Codable {
    var id: UUID
    var nome: String
    var criadaEm: Date
}

nonisolated struct ReforcoDoLimiteDTO: Codable {
    var id: UUID
    var ano: Int
    var mes: Int
    var valor: Decimal
    var motivo: String?
    var criadoEm: Date
    var categoriaId: UUID?
}

nonisolated struct RecorrenteDTO: Codable {
    var id: UUID
    var nome: String
    var valor: Decimal
    var diaDoMes: Int
    var ativa: Bool
    var ultimoPagamentoEm: Date?
    var eSubscricao: Bool
    var fimDaFidelizacao: Date?
    var ultimaPerguntaDeUso: Date?
    var categoriaId: UUID?
}

nonisolated struct DefinicoesDoMesDTO: Codable {
    var id: UUID
    var ano: Int
    var mes: Int
    var rendimentoEsperado: Decimal
    var poupancaPlaneada: Decimal
}

nonisolated struct ConsultaDeCompraDTO: Codable {
    var id: UUID
    var produto: String
    var precoConsultado: Decimal
    var precoNormal: Decimal?
    var precoMaisBarato: Decimal?
    var lojaMaisBarata: String?
    var veredicto: String
    var nivelRaw: String
    var problemas: [String]
    var alternativaNome: String?
    var alternativaPreco: Decimal?
    var fontes: [FonteDePreco]
    var consultadaEm: Date
    var decisaoRaw: String?
    var aVigiar: Bool
    var precoAlvo: Decimal?
}

nonisolated struct CartaoDaCarteiraDTO: Codable {
    var id: UUID
    var nomeDoCartao: String
    var contaId: UUID?
}

nonisolated struct SugestaoDeRecorrenteIgnoradaDTO: Codable {
    var id: UUID
    var nome: String
}

nonisolated struct GarantiaDTO: Codable {
    var id: UUID
    var produto: String
    var loja: String?
    var dataDaCompra: Date
    var valor: Decimal
    var duracaoEmMeses: Int
    var prazoDeDevolucao: Date?
    var fotoDoTalao: Data?
    var criadaEm: Date
}

nonisolated struct PerfilFinanceiroDTO: Codable {
    var id: UUID
    var respostasJSON: Data
    var atualizadoEm: Date
    var direitosVistos: [String]
}

nonisolated struct EstadoDeVerificacaoDTO: Codable {
    var idDaVerificacao: String
    var estadoRaw: String
    var atualizadoEm: Date
}

nonisolated struct DividaDTO: Codable {
    var id: UUID
    var nome: String
    var tipoRaw: String
    var saldo: Decimal
    var taxaAnual: Decimal
    var prestacao: Decimal
    var diaDoMes: Int
    var precoOriginal: Decimal?
    var prestacoesEmFalta: Int?
    var criadaEm: Date
}

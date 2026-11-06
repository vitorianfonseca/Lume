import AppIntents
import SwiftData

/// A ação que a automação "Mensagem" ou "Email" dos Atalhos chama quando o
/// banco manda um alerta de movimento: lê o texto e regista em segundo
/// plano. Apanha o que o Apple Pay não vê — o cartão físico, as compras
/// online, o MB Way. Ver Perfil → Registo automático para os passos.
struct RegistarAlertaIntent: AppIntent {
    static let title: LocalizedStringResource = "Registar alerta do banco"
    static let description = IntentDescription(
        "Lê um SMS ou email do banco e regista o movimento na Lume. Mensagens que não sejam movimentos são ignoradas."
    )
    static let openAppWhenRun = false

    @Parameter(title: "Texto do alerta")
    var texto: String

    @MainActor
    func perform() async throws -> some IntentResult {
        // Códigos, avisos e publicidade não são movimentos: em silêncio.
        guard let alerta = LeitorDeAlertas.ler(texto) else { return .result() }

        let contexto = ContentorDeDados.producao().mainContext
        let agora = Date.now
        let recentes = (try? contexto.fetch(FetchDescriptor<Transacao>(
            sortBy: [SortDescriptor(\.data, order: .reverse)]
        ))) ?? []
        guard !LeitorDeAlertas.eDuplicado(
            alerta,
            agora: agora,
            entre: recentes.prefix(30).map { .init(valor: $0.valor, tipo: $0.tipo, data: $0.criadaEm) }
        ) else { return .result() }

        let categorias = (try? contexto.fetch(FetchDescriptor<Categoria>())) ?? []
        let contas = (try? contexto.fetch(FetchDescriptor<Conta>())) ?? []
        let nome = alerta.loja ?? String(localized: "Movimento do banco")
        let proposta = PropostaDeTransacao(
            valor: alerta.valor, tipo: alerta.tipo, descricao: nome, loja: nome, nomeDaCategoria: nil, data: agora
        )
        let nomeDaCategoria = HojeViewModel.categoriaSugerida(
            para: proposta, textoOriginal: texto, categoriaDoInterpretador: nil, categorias: categorias
        )
        let recorrentes = (try? contexto.fetch(FetchDescriptor<Recorrente>())) ?? []
        let recorrente = Recorrente.correspondente(descricao: nome, loja: nome, entre: recorrentes)

        let transacao = Transacao(
            valor: alerta.valor,
            tipo: alerta.tipo,
            descricao: nome,
            loja: nome,
            data: agora,
            categoria: categorias.first { $0.nome == nomeDaCategoria },
            conta: contas.first(where: \.principal) ?? contas.first,
            recorrente: recorrente,
            origem: .alerta
        )
        recorrente?.ultimoPagamentoEm = agora
        contexto.insert(transacao)
        try? contexto.save()

        let primeiro = !UserDefaults.standard.bool(forKey: Self.chaveDoPrimeiro)
        UserDefaults.standard.set(true, forKey: Self.chaveDoPrimeiro)
        await NotificadorDePagamentos.avisarRegistado(transacao, primeiro: primeiro)
        return .result()
    }

    static let chaveDoPrimeiro = "recebeuAlertaDoBanco"
}

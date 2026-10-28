import Foundation

/// Uma conversa com a Lumi: as mensagens, um nome (escolhido ou tirado da
/// primeira pergunta) e se está arquivada.
nonisolated struct ConversaGuardada: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    /// O nome dado à mão; `nil` usa a primeira pergunta.
    var titulo: String?
    var criadaEm = Date.now
    var atualizadaEm = Date.now
    var arquivada = false
    var mensagens: [MensagemDaLumi] = []

    /// O nome a mostrar: o escolhido ou, sem ele, a primeira pergunta
    /// cortada nas palavras (até 40 letras).
    var tituloVisivel: String {
        if let titulo, !titulo.isEmpty { return titulo }
        let primeira = mensagens.first { $0.autor == .pessoa }?.texto
            ?? mensagens.first?.texto
            ?? String(localized: "Nova conversa")
        let limpa = primeira.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        guard limpa.count > 40 else { return limpa }
        var corte = String(limpa.prefix(40))
        if let espaco = corte.lastIndex(of: " ") { corte = String(corte[..<espaco]) }
        return corte.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces)) + "…"
    }

    /// A última fala, para a pré-visualização na lista.
    var ultimaFala: String { mensagens.last?.texto ?? "" }
}

/// Todas as conversas com a Lumi. Valor puro: quem o guarda é o
/// `HistoricoDaLumi`, quem o mostra é a `ConversaDaLumi`.
nonisolated struct ArquivoDeConversas: Codable, Equatable, Sendable {
    static let maximoDeMensagens = 200

    private(set) var conversas: [ConversaGuardada] = []

    var ativas: [ConversaGuardada] {
        conversas.filter { !$0.arquivada }.sorted { $0.atualizadaEm > $1.atualizadaEm }
    }

    var arquivadas: [ConversaGuardada] {
        conversas.filter(\.arquivada).sorted { $0.atualizadaEm > $1.atualizadaEm }
    }

    func conversa(_ id: UUID?) -> ConversaGuardada? {
        conversas.first { $0.id == id }
    }

    /// Junta a mensagem à conversa `id` ou, sem ela (ou se já não existe),
    /// abre uma nova. Devolve a conversa onde ficou.
    @discardableResult
    mutating func acrescentar(_ mensagem: MensagemDaLumi, em id: UUID?) -> UUID {
        if let i = indice(id) {
            conversas[i].mensagens.append(mensagem)
            conversas[i].mensagens = Array(conversas[i].mensagens.suffix(Self.maximoDeMensagens))
            conversas[i].atualizadaEm = mensagem.data
            return conversas[i].id
        }
        let nova = ConversaGuardada(criadaEm: mensagem.data, atualizadaEm: mensagem.data, mensagens: [mensagem])
        conversas.append(nova)
        return nova.id
    }

    /// Substitui as mensagens (um cartão que mudou de estado), sem mexer na data.
    mutating func substituir(_ mensagens: [MensagemDaLumi], em id: UUID) {
        guard let i = indice(id) else { return }
        conversas[i].mensagens = mensagens
    }

    mutating func renomear(_ id: UUID, para nome: String) {
        guard let i = indice(id) else { return }
        let limpo = nome.trimmingCharacters(in: .whitespacesAndNewlines)
        conversas[i].titulo = limpo.isEmpty ? nil : limpo
    }

    mutating func arquivar(_ id: UUID, _ arquivada: Bool) {
        guard let i = indice(id) else { return }
        conversas[i].arquivada = arquivada
    }

    mutating func apagar(_ id: UUID) {
        conversas.removeAll { $0.id == id }
    }

    private func indice(_ id: UUID?) -> Int? {
        guard let id else { return nil }
        return conversas.firstIndex { $0.id == id }
    }
}

extension ArquivoDeConversas {
    /// A conversa única de antes de haver histórico passa a ser a primeira.
    init(migrando mensagens: [MensagemDaLumi]) {
        guard !mensagens.isEmpty else { return }
        conversas = [ConversaGuardada(
            criadaEm: mensagens.first?.data ?? .now,
            atualizadaEm: mensagens.last?.data ?? .now,
            mensagens: mensagens
        )]
    }
}

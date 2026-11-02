import Foundation
import Observation
import SwiftData

/// O estado da conversa no ecrã: as mensagens, o "a pensar" e as ações dos
/// cartões. O motor faz as contas; isto só guarda e atualiza a conversa.
@Observable @MainActor
final class ConversaDaLumi {
    /// Uma só conversa para a app: o separador da Lumi e a Lumi aberta a
    /// partir do Registar mostram e guardam a mesma.
    static let partilhada = ConversaDaLumi()

    private(set) var arquivo = ArquivoDeConversas()
    /// A conversa aberta; `nil` é uma conversa nova, ainda sem mensagens.
    private(set) var atual: UUID?
    /// Ao abrir a app, a Lumi mostra primeiro o histórico. Vive só neste
    /// processo: voltar à Lumi sem fechar a app continua a conversa;
    /// fechar a app e voltar a abrir mostra o histórico outra vez.
    private(set) var aVerHistorico = true
    private(set) var aPensar = false

    var mensagens: [MensagemDaLumi] { arquivo.conversa(atual)?.mensagens ?? [] }
    var conversaAtual: ConversaGuardada? { arquivo.conversa(atual) }
    private let historico: HistoricoDaLumi
    private var motor: MotorDaLumi?

    /// Barato de propósito: o `@State` volta a criar isto a cada redesenho
    /// da vista mãe — o histórico só se lê em `ligar`.
    init(historico: HistoricoDaLumi = HistoricoDaLumi()) {
        self.historico = historico
    }

    func ligar(_ contexto: ModelContext) {
        guard motor == nil else { return }
        arquivo = historico.carregar()
        // Sem conversas não há histórico para ver: começa logo uma.
        if arquivo.conversas.isEmpty { aVerHistorico = false }
        motor = MotorDaLumi(
            contexto: contexto,
            classificador: ClassificadorComRecurso.padrao(),
            redator: RedatorComRecurso.padrao(),
            temPlus: { LojaDaLume.partilhada.temPlus }
        )
    }

    func enviar(_ texto: String, sugestao: Bool = false) async {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty, let motor, !aPensar else { return }
        let anteriores = mensagens
        let id = acrescentar(MensagemDaLumi(autor: .pessoa, texto: limpo))
        aPensar = true
        let resposta = await comPausa { await motor.responder(limpo, soRegras: sugestao, anteriores: anteriores) }
        aPensar = false
        acrescentar(resposta, em: id)
    }

    /// Abre a conversa já com um pedido (ex.: a receita acabada de registar).
    /// Começa sempre uma conversa nova: é outro assunto.
    func pedir(_ intencao: IntencaoDaLumi, comoTexto texto: String) async {
        guard let motor, !aPensar else { return }
        novaConversa()
        let id = acrescentar(MensagemDaLumi(autor: .pessoa, texto: texto))
        aPensar = true
        let resposta = await comPausa { await motor.responder(a: intencao) }
        aPensar = false
        acrescentar(resposta, em: id)
    }

    /// Uma frase com os números do mês, para quando se toca na Lumi.
    func fraseRapida() -> String? { motor?.fraseRapida() }

    /// O mês num relance, para o cartão do histórico.
    func relance() -> MotorDaLumi.Relance? { motor?.relance() }

    // MARK: - Histórico

    func novaConversa() {
        atual = nil
        aVerHistorico = false
    }

    func abrir(_ id: UUID) {
        atual = id
        aVerHistorico = false
    }

    func verHistorico() {
        aVerHistorico = true
    }

    func renomear(_ id: UUID, para nome: String) {
        arquivo.renomear(id, para: nome)
        historico.guardar(arquivo)
    }

    func arquivar(_ id: UUID, _ arquivada: Bool = true) {
        arquivo.arquivar(id, arquivada)
        historico.guardar(arquivo)
    }

    func apagar(_ id: UUID) {
        arquivo.apagar(id)
        if atual == id { atual = nil }
        historico.guardar(arquivo)
    }

    /// "Repor a app": todas as conversas, também as arquivadas.
    func apagarTudo() {
        arquivo = ArquivoDeConversas()
        atual = nil
        aVerHistorico = false
        historico.apagar()
    }

    /// Apaga a conversa aberta.
    func apagarConversa() {
        if let atual { apagar(atual) }
    }

    // MARK: - Ações dos cartões

    func aplicar(mensagem: UUID, cartao indice: Int) {
        guard let motor, case .repartir(let valor, let partes, let ano, let mes, .proposta) = cartao(mensagem, indice) else { return }
        if motor.aplicarReparticao(valor: valor, partes: partes, ano: ano, mes: mes) {
            mudar(mensagem, indice, para: .repartir(valor: valor, partes: partes, ano: ano, mes: mes, estado: .feito))
        } else {
            mudar(mensagem, indice, para: .repartir(valor: valor, partes: partes, ano: ano, mes: mes, estado: .recusado))
            acrescentar(MensagemDaLumi(
                autor: .lumi,
                texto: String(localized: "Esta proposta já não serve: é de outro mês ou mudou alguma categoria. Diz-me outra vez quanto entrou e eu faço uma nova."),
                sugestoes: [String(localized: "Recebi \(FormatadorDeMoeda.texto(valor))")]
            ))
        }
    }

    /// Depois de "Ajustar": a mesma proposta com os valores mudados à mão.
    func substituirPartes(mensagem: UUID, cartao indice: Int, partes: [RepartidorDeExtra.Parte]) {
        guard case .repartir(let valor, _, let ano, let mes, .proposta) = cartao(mensagem, indice) else { return }
        mudar(mensagem, indice, para: .repartir(valor: valor, partes: partes, ano: ano, mes: mes, estado: .proposta))
    }

    func jaCancelei(mensagem: UUID, cartao indice: Int) {
        guard let motor, case .cancelar(let id, let nome, let porAno, let pagina, let texto, .proposta) = cartao(mensagem, indice) else { return }
        motor.marcarCancelada(id: id)
        mudar(mensagem, indice, para: .cancelar(id: id, nome: nome, porAno: porAno, pagina: pagina, texto: texto, estado: .feito))
        acrescentar(MensagemDaLumi(
            autor: .lumi,
            texto: String(localized: "Feito. A \(nome) deixou de contar no teu mês: são \(FormatadorDeMoeda.texto(porAno)) por ano que ficam contigo.")
        ))
    }

    func manter(mensagem: UUID, cartao indice: Int) {
        guard let motor else { return }
        switch cartao(mensagem, indice) {
        case .subscricao(let veredicto, .proposta):
            motor.manter(id: veredicto.id)
            mudar(mensagem, indice, para: .subscricao(veredicto, estado: .recusado))
        case .cancelar(let id, let nome, let porAno, let pagina, let texto, .proposta):
            motor.manter(id: id)
            mudar(mensagem, indice, para: .cancelar(id: id, nome: nome, porAno: porAno, pagina: pagina, texto: texto, estado: .recusado))
        default:
            break
        }
    }

    /// "Cancelar" num cartão de subscrição: a Lumi prepara o cancelamento.
    func prepararCancelamento(mensagem: UUID, cartao indice: Int) {
        guard let motor, case .subscricao(let veredicto, .proposta) = cartao(mensagem, indice),
              let cartaoDeCancelar = motor.cartaoDeCancelar(id: veredicto.id) else { return }
        mudar(mensagem, indice, para: .subscricao(veredicto, estado: .feito))
        acrescentar(MensagemDaLumi(autor: .pessoa, texto: String(localized: "Cancelar \(veredicto.nome)")))
        acrescentar(MensagemDaLumi(
            autor: .lumi,
            texto: String(localized: "Não consigo cancelar a \(veredicto.nome) por ti, porque não tenho acesso à tua conta lá. Mas deixo tudo pronto: abre a página ou envia o pedido e depois carrega em «Já cancelei»."),
            cartoes: [cartaoDeCancelar]
        ))
    }

    // MARK: - Ajudantes

    /// Os pontos de "a escrever" ficam pelo menos um instante: uma resposta
    /// instantânea fazia o balão piscar e parecia que nem tinha pensado.
    private func comPausa(_ responder: () async -> MensagemDaLumi) async -> MensagemDaLumi {
        let inicio = ContinuousClock.now
        let resposta = await responder()
        let falta = .milliseconds(850) - (ContinuousClock.now - inicio)
        if falta > .zero { try? await Task.sleep(for: falta) }
        return resposta
    }

    private func cartao(_ mensagem: UUID, _ indice: Int) -> CartaoDaLumi? {
        guard let m = mensagens.first(where: { $0.id == mensagem }), m.cartoes.indices.contains(indice) else { return nil }
        return m.cartoes[indice]
    }

    private func mudar(_ mensagem: UUID, _ indice: Int, para novo: CartaoDaLumi) {
        guard let atual else { return }
        var lista = mensagens
        guard let i = lista.firstIndex(where: { $0.id == mensagem }), lista[i].cartoes.indices.contains(indice) else { return }
        lista[i].cartoes[indice] = novo
        arquivo.substituir(lista, em: atual)
        historico.guardar(arquivo)
    }

    /// Junta à conversa `id` (por omissão a aberta). A resposta vai para
    /// a conversa onde se perguntou, mesmo que entretanto se abra outra.
    @discardableResult
    private func acrescentar(_ mensagem: MensagemDaLumi, em id: UUID? = nil) -> UUID {
        let destino = arquivo.acrescentar(mensagem, em: id ?? atual)
        if id == nil || id == atual { atual = destino }
        historico.guardar(arquivo)
        return destino
    }
}

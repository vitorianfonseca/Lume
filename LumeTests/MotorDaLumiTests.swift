import Foundation
import SwiftData
import Testing
@testable import Lume

@MainActor
@Suite("Lumi: o motor responde com dados reais e só muda o que se confirma", .serialized)
struct MotorDaLumiTests {
    private let contentor: ModelContainer
    private var contexto: ModelContext { contentor.mainContext }

    private let hoje: Date = {
        Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 15, hour: 12))!
    }()

    init() throws {
        let configuracao = ModelConfiguration(schema: ContentorDeDados.esquema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        contentor = try ModelContainer(for: ContentorDeDados.esquema, configurations: [configuracao])
    }

    private func motor(plus: Bool = true) -> MotorDaLumi {
        MotorDaLumi(contexto: contexto, classificador: ClassificadorPorRegras(), redator: nil, temPlus: { plus }, hoje: { [hoje] in hoje })
    }

    @Test("Aplicar a repartição reforça os limites só deste mês, a meta e o rendimento")
    func aplicar() throws {
        let restauracao = Categoria(nome: "Restauração", simbolo: "fork.knife", corHex: "C9A45A", orcamentoMensal: 60)
        let meta = Meta(nome: "Férias", valorAlvo: 300, valorPoupado: 200)
        contexto.insert(restauracao)
        contexto.insert(meta)
        contexto.insert(DefinicoesDoMes(ano: 2026, mes: 10, rendimentoEsperado: 1000, poupancaPlaneada: 100))
        try contexto.save()

        motor().aplicarReparticao(valor: 10, partes: [
            .init(destino: .categoria("Restauração"), valor: 4, motivo: .proporcao),
            .init(destino: .meta(meta.id, "Férias"), valor: 4, motivo: .metaComPrazo(porMes: 20)),
            .init(destino: .folga, valor: 2, motivo: .folga),
        ], ano: 2026, mes: 10)

        #expect(restauracao.limite(ano: 2026, mes: 10) == 64)
        #expect(restauracao.limite(ano: 2026, mes: 11) == 60)
        #expect(restauracao.orcamentoMensal == 60)
        #expect(meta.valorPoupado == 204)
        #expect(try contexto.fetch(FetchDescriptor<ReforcoDaMeta>()).count == 1)
        let definicoes = try #require(try contexto.fetch(FetchDescriptor<DefinicoesDoMes>()).first)
        #expect(definicoes.rendimentoEsperado == 1010)
        #expect(definicoes.poupancaPlaneada == 104)
    }

    @Test("Pedir um documento: a Lumi encontra-o no banco, sem o texto lido no cartão")
    func documentos() async throws {
        let semNada = await motor().responder("encontra a fatura da EDP")
        #expect(semNada.cartoes == [.abrirDocumentos])

        let edp = Documento(titulo: "Fatura EDP · setembro 2026", tipo: .fatura, entidade: "EDP", texto: "eletricidade")
        contexto.insert(edp)
        contexto.insert(Documento(titulo: "Contrato de arrendamento", tipo: .contrato, entidade: "Senhorio"))
        try contexto.save()

        let resposta = await motor().responder("encontra a fatura da EDP")
        guard case .documentos(let fichas) = resposta.cartoes.first else {
            Issue.record("Esperava o cartão dos documentos")
            return
        }
        #expect(fichas.map(\.id) == [edp.id])
        #expect(fichas.first?.texto == "")

        // Sem dizer o quê: os mais recentes.
        let todos = await motor(plus: false).responder("os meus documentos")
        guard case .documentos(let recentes) = todos.cartoes.first else {
            Issue.record("Esperava os documentos recentes, mesmo sem Plus")
            return
        }
        #expect(recentes.count == 2)
    }

    @Test("Uma proposta de outro mês não se aplica")
    func propostaDeOutroMes() throws {
        let casa = Categoria(nome: "Casa", simbolo: "house", corHex: "C9A45A", orcamentoMensal: 100)
        contexto.insert(casa)
        try contexto.save()
        let aplicada = motor().aplicarReparticao(valor: 10, partes: [.init(destino: .categoria("Casa"), valor: 10, motivo: .proporcao)], ano: 2026, mes: 9)
        #expect(!aplicada)
        #expect(casa.limite(ano: 2026, mes: 10) == 100)
        #expect(casa.limite(ano: 2026, mes: 9) == 100)
    }

    @Test("Se uma categoria da proposta já não existe, nada se aplica")
    func categoriaDesaparecida() throws {
        contexto.insert(DefinicoesDoMes(ano: 2026, mes: 10, rendimentoEsperado: 1000))
        try contexto.save()
        let aplicada = motor().aplicarReparticao(valor: 10, partes: [.init(destino: .categoria("Apagada"), valor: 10, motivo: .proporcao)], ano: 2026, mes: 10)
        #expect(!aplicada)
        #expect(try contexto.fetch(FetchDescriptor<DefinicoesDoMes>()).first?.rendimentoEsperado == 1000)
    }

    @Test("Uma nova divisão do mês apaga os reforços desse mês, para não contarem duas vezes")
    func novaDivisaoApagaReforcos() throws {
        let casa = Categoria(nome: "Casa", simbolo: "house", corHex: "C9A45A", orcamentoMensal: 100)
        contexto.insert(casa)
        contexto.insert(ReforcoDoLimite(ano: 2026, mes: 10, valor: 10, categoria: casa))
        contexto.insert(ReforcoDoLimite(ano: 2026, mes: 9, valor: 5, categoria: casa))
        try contexto.save()
        ReforcoDoLimite.apagarDoMes(ano: 2026, mes: 10, em: contexto)
        #expect(casa.limite(ano: 2026, mes: 10) == 100)
        #expect(casa.limite(ano: 2026, mes: 9) == 105)
    }

    @Test("Marcar como cancelada só desativa essa subscrição")
    func cancelar() throws {
        let a = Recorrente(nome: "Netflix", valor: 10, diaDoMes: 5, eSubscricao: true)
        let b = Recorrente(nome: "Netflix", valor: 10, diaDoMes: 20, eSubscricao: true)
        contexto.insert(a)
        contexto.insert(b)
        try contexto.save()

        motor().marcarCancelada(id: b.id)
        #expect(a.ativa)
        #expect(!b.ativa)
    }

    @Test("Manter regista que ainda se usa")
    func manter() throws {
        let ginasio = Recorrente(nome: "Ginásio", valor: 30, diaDoMes: 1, eSubscricao: true)
        contexto.insert(ginasio)
        try contexto.save()
        motor().manter(id: ginasio.id)
        #expect(ginasio.ultimaPerguntaDeUso == hoje)
    }

    @Test("Sem Plus, as subscrições levam ao convite do Plus")
    func semPlus() async {
        let resposta = await motor(plus: false).responder("Que subscrições não valem a pena?")
        #expect(resposta.cartoes == [.plus])
    }

    @Test("Sem Plus, onde gasto mais continua a responder")
    func gastosGratis() async throws {
        let categoria = Categoria(nome: "Supermercado", simbolo: "cart", corHex: "C9A45A")
        contexto.insert(categoria)
        contexto.insert(Transacao(valor: 40, descricao: "Compras", data: hoje, categoria: categoria))
        try contexto.save()
        let resposta = await motor(plus: false).responder("Onde gasto mais?")
        guard case .gastos(let resumo) = resposta.cartoes.first else { Issue.record("Sem cartão de gastos"); return }
        #expect(resumo.total == 40)
    }

    @Test("O relance do mês diz o total, onde vai mais e, sem gastos, nada")
    func relance() throws {
        #expect(motor().relance() == nil)
        let casa = Categoria(nome: "Casa", simbolo: "house", corHex: "C9A45A")
        let supermercado = Categoria(nome: "Supermercado", simbolo: "cart", corHex: "C9A45A")
        contexto.insert(casa)
        contexto.insert(supermercado)
        contexto.insert(Transacao(valor: 500, descricao: "Renda", data: hoje, categoria: casa))
        contexto.insert(Transacao(valor: 40, descricao: "Compras", data: hoje, categoria: supermercado))
        try contexto.save()
        let relance = try #require(motor().relance())
        #expect(relance.total == 540)
        #expect(relance.maiorCategoria == "Casa")
        #expect(relance.valorDaMaior == 500)
        #expect(relance.mes == 10)
    }

    @Test("Recebi 10 € propõe uma repartição que soma 10 €")
    func repartir() async {
        contexto.insert(Categoria(nome: "Casa", simbolo: "house", corHex: "C9A45A", orcamentoMensal: 200))
        let resposta = await motor().responder("recebi 10 €")
        guard case .repartir(let valor, let partes, _, _, let estado) = resposta.cartoes.first else { Issue.record("Sem cartão"); return }
        #expect(valor == 10)
        #expect(estado == .proposta)
        #expect(partes.reduce(Decimal.zero) { $0 + $1.valor } == 10)
    }

    @Test("Cancelar a Netflix dá o cartão com a página do serviço")
    func cartaoDeCancelar() async throws {
        let netflix = Recorrente(nome: "Netflix", valor: 10, diaDoMes: 5, eSubscricao: true)
        contexto.insert(netflix)
        try contexto.save()
        let resposta = await motor().responder("cancela a netflix")
        guard case .cancelar(let id, _, let porAno, let pagina, _, _) = resposta.cartoes.first else { Issue.record("Sem cartão"); return }
        #expect(id == netflix.id)
        #expect(porAno == 120)
        #expect(pagina?.host == "www.netflix.com")
    }

    @Test("As sugestões da própria Lumi percebem-se pelas regras, sem passar pelo modelo")
    func sugestoesPelasRegras() async {
        struct Avaria: ClassificadorDaLumi {
            func classificar(_ texto: String, subscricoes: [String], hoje: Date) async throws -> IntencaoDaLumi { .foraDoAmbito }
        }
        let motor = MotorDaLumi(contexto: contexto, classificador: Avaria(), redator: nil, temPlus: { true }, hoje: { [hoje] in hoje })
        let resposta = await motor.responder("Onde posso poupar?", soRegras: true)
        #expect(!resposta.texto.contains("Só consigo"))
    }

    @Test("Cada conversa guarda só as últimas 200 mensagens")
    func historico() throws {
        let pasta = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let historico = HistoricoDaLumi(pasta: pasta)
        var arquivo = ArquivoDeConversas()
        var id: UUID?
        for i in 0..<205 { id = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "m\(i)"), em: id) }
        historico.guardar(arquivo)
        let lidas = historico.carregar().conversas.first?.mensagens ?? []
        #expect(lidas.count == 200)
        #expect(lidas.first?.texto == "m5")
        historico.apagar()
        #expect(historico.carregar().conversas.isEmpty)
    }
}

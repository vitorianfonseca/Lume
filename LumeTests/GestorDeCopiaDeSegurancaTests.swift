import Foundation
import SwiftData
import Testing
@testable import Lume

// .serialized: cada teste cria o seu próprio ModelContainer a partir do
// mesmo Schema estático — construí-los ao mesmo tempo em threads diferentes
// fazia o SwiftData rebentar ao registar o modelo.
@MainActor
@Suite("Cópia de segurança: exportar e importar preserva tudo", .serialized)
struct GestorDeCopiaDeSegurancaTests {
    // O contentor tem de viver tanto como o teste: devolver só o
    // `mainContext` deixava-o ser libertado, e o SwiftData rebentava
    // (EXC_BREAKPOINT) ao usar o contexto órfão.
    private let contentor: ModelContainer

    init() throws {
        let configuracao = ModelConfiguration(schema: ContentorDeDados.esquema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        contentor = try ModelContainer(for: ContentorDeDados.esquema, configurations: [configuracao])
    }

    private func novoContexto() throws -> ModelContext {
        contentor.mainContext
    }

    @Test("Uma transação liga de volta à mesma categoria, conta e recorrente depois de importar")
    func relacoesDaTransacaoSobrevivem() async throws {
        let contexto = try novoContexto()

        let categoria = Categoria(nome: "Restauração", simbolo: "fork.knife", corHex: "C9A45A")
        let conta = Conta(nome: "Revolut", tipo: .aOrdem, saldoInicial: 100)
        let recorrente = Recorrente(nome: "Netflix", valor: 12.99, diaDoMes: 5, categoria: categoria)
        contexto.insert(categoria)
        contexto.insert(conta)
        contexto.insert(recorrente)

        let transacao = Transacao(
            valor: 24.5, tipo: .despesa, descricao: "Jantar fora", loja: "Time Out",
            data: .now, categoria: categoria, conta: conta, recorrente: recorrente, origem: .texto
        )
        transacao.fotoDoTalao = Data([0x01, 0x02, 0x03])
        contexto.insert(transacao)
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let transacoes = try contexto.fetch(FetchDescriptor<Transacao>())
        #expect(transacoes.count == 1)
        let importada = try #require(transacoes.first)
        #expect(importada.descricao == "Jantar fora")
        #expect(importada.valor == 24.5)
        #expect(importada.categoria?.nome == "Restauração")
        #expect(importada.conta?.nome == "Revolut")
        #expect(importada.recorrente?.nome == "Netflix")
        #expect(importada.fotoDoTalao == Data([0x01, 0x02, 0x03]))
    }

    @Test("Um reforço de objetivo liga de volta ao mesmo objetivo depois de importar")
    func relacaoDoReforcoSobrevive() async throws {
        let contexto = try novoContexto()

        let meta = Meta(nome: "Fundo de emergência", valorAlvo: 5000, valorPoupado: 1200)
        contexto.insert(meta)
        contexto.insert(ReforcoDaMeta(valor: 200, data: .now, meta: meta))
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let reforcos = try contexto.fetch(FetchDescriptor<ReforcoDaMeta>())
        #expect(reforcos.count == 1)
        #expect(reforcos.first?.meta?.nome == "Fundo de emergência")
    }

    @Test("Importar substitui os dados antigos em vez de os somar")
    func importarSubstituiNaoSoma() async throws {
        let contexto = try novoContexto()
        contexto.insert(Categoria(nome: "Antiga", simbolo: "tag", corHex: "000000"))
        try contexto.save()
        let dadosComUmaCategoria = try GestorDeCopiaDeSeguranca.exportar(de: contexto)

        contexto.insert(Categoria(nome: "Extra", simbolo: "tag", corHex: "000000"))
        try contexto.save()
        #expect(try contexto.fetch(FetchDescriptor<Categoria>()).count == 2)

        try GestorDeCopiaDeSeguranca.importar(dadosComUmaCategoria, para: contexto)
        let categorias = try contexto.fetch(FetchDescriptor<Categoria>())
        #expect(categorias.count == 1)
        #expect(categorias.first?.nome == "Antiga")
    }

    @Test("Uma garantia mantém o produto, o valor e a foto do talão")
    func garantiaSobrevive() async throws {
        let contexto = try novoContexto()
        let garantia = Garantia(produto: "Máquina de café", loja: "Worten", dataDaCompra: .now, valor: 349, duracaoEmMeses: 24, fotoDoTalao: Data([0x09]))
        contexto.insert(garantia)
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let garantias = try contexto.fetch(FetchDescriptor<Garantia>())
        #expect(garantias.count == 1)
        #expect(garantias.first?.produto == "Máquina de café")
        #expect(garantias.first?.valor == 349)
        #expect(garantias.first?.fotoDoTalao == Data([0x09]))
    }
}

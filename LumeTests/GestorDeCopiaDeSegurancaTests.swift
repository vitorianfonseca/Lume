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

    @Test("O design do cartão sobrevive à cópia de segurança")
    func desenhoDoCartaoSobrevive() async throws {
        let contexto = try novoContexto()
        let conta = Conta(nome: "CGD")
        conta.desenho = .cobre
        contexto.insert(conta)
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let importada = try #require(try contexto.fetch(FetchDescriptor<Conta>()).first)
        #expect(importada.desenho == .cobre)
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

    @Test("Um reforço do limite volta com o mês, o valor e a categoria")
    func reforcoDoLimiteSobrevive() async throws {
        let contexto = try novoContexto()
        let categoria = Categoria(nome: "Restauração", simbolo: "fork.knife", corHex: "C9A45A", orcamentoMensal: 100)
        contexto.insert(categoria)
        contexto.insert(ReforcoDoLimite(ano: 2026, mes: 10, valor: 4.5, motivo: "Extra", categoria: categoria))
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let reforcos = try contexto.fetch(FetchDescriptor<ReforcoDoLimite>())
        #expect(reforcos.count == 1)
        let reforco = try #require(reforcos.first)
        #expect(reforco.valor == 4.5)
        #expect(reforco.mes == 10)
        #expect(reforco.categoria?.nome == "Restauração")
        #expect(reforco.categoria?.limite(ano: 2026, mes: 10) == 104.5)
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

    @Test("Uma dívida mantém o nome, o saldo e a taxa")
    func dividaSobrevive() async throws {
        let contexto = try novoContexto()
        let divida = Divida(nome: "Cartão", tipo: .cartao, saldo: 1200, taxaAnual: Decimal(string: "0.18")!, prestacao: 60, diaDoMes: 8)
        contexto.insert(divida)
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let dividas = try contexto.fetch(FetchDescriptor<Divida>())
        #expect(dividas.count == 1)
        #expect(dividas.first?.nome == "Cartão")
        #expect(dividas.first?.saldo == 1200)
        #expect(dividas.first?.taxaAnual == Decimal(string: "0.18"))
        #expect(dividas.first?.tipo == .cartao)
    }

    @Test("As respostas do questionário e as verificações voltam iguais")
    func perfilSobrevive() async throws {
        let contexto = try novoContexto()
        let perfil = PerfilFinanceiro.atual(em: contexto)
        perfil.respostas = Respostas(valores: ["habitacao": .texto("arrendada"), "temFilhos": .booleano(false)])
        contexto.insert(EstadoDeVerificacao(idDaVerificacao: "efatura", estado: .feito))
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let perfis = try contexto.fetch(FetchDescriptor<PerfilFinanceiro>())
        #expect(perfis.count == 1)
        #expect(perfis.first?.respostas["habitacao"] == .texto("arrendada"))
        let estados = try contexto.fetch(FetchDescriptor<EstadoDeVerificacao>())
        #expect(estados.first?.estado == .feito)
    }

    @Test("A ligação de uma categoria ao IRS sobrevive")
    func deducaoDaCategoriaSobrevive() async throws {
        let contexto = try novoContexto()
        let categoria = Categoria(nome: "Saúde", simbolo: "cross", corHex: "C9A45A")
        categoria.deducao = .saude
        contexto.insert(categoria)
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        #expect(try contexto.fetch(FetchDescriptor<Categoria>()).first?.deducao == .saude)
    }

    @Test("Uma cópia antiga, sem os campos novos, importa sem erro")
    func copiaAntigaSemCamposNovos() async throws {
        let contexto = try novoContexto()
        contexto.insert(Categoria(nome: "Casa", simbolo: "house", corHex: "C9A45A"))
        contexto.insert(Divida(nome: "Para apagar", tipo: .credito, saldo: 10, taxaAnual: 0, prestacao: 1, diaDoMes: 1))
        try contexto.save()

        var json = try #require(JSONSerialization.jsonObject(with: GestorDeCopiaDeSeguranca.exportar(de: contexto)) as? [String: Any])
        for chave in ["perfis", "verificacoes", "dividas"] { json.removeValue(forKey: chave) }
        var categorias = try #require(json["categorias"] as? [[String: Any]])
        categorias[0].removeValue(forKey: "deducaoRaw")
        json["categorias"] = categorias
        let antiga = try JSONSerialization.data(withJSONObject: json)

        try GestorDeCopiaDeSeguranca.importar(antiga, para: contexto)
        #expect(try contexto.fetch(FetchDescriptor<Divida>()).isEmpty)
        #expect(try contexto.fetch(FetchDescriptor<Categoria>()).count == 1)
    }

    @Test("Uma pasta de documentos volta com o nome e os documentos lá dentro")
    func pastaDeDocumentosSobrevive() async throws {
        let contexto = try novoContexto()
        let pasta = PastaDeDocumentos(nome: "Casa")
        contexto.insert(pasta)
        let dentro = Documento(titulo: "Fatura EDP", tipo: .fatura)
        dentro.pastaID = pasta.id
        contexto.insert(dentro)
        contexto.insert(Documento(titulo: "Solto", tipo: .outro))
        try contexto.save()

        let dados = try GestorDeCopiaDeSeguranca.exportar(de: contexto)
        try GestorDeCopiaDeSeguranca.importar(dados, para: contexto)

        let pastas = try contexto.fetch(FetchDescriptor<PastaDeDocumentos>())
        #expect(pastas.count == 1)
        #expect(pastas.first?.nome == "Casa")
        let documentos = try contexto.fetch(FetchDescriptor<Documento>())
        #expect(documentos.first { $0.titulo == "Fatura EDP" }?.pastaID == pastas.first?.id)
        #expect(documentos.first { $0.titulo == "Solto" }?.pastaID == nil)
    }
}

import Foundation
import Testing
@testable import Lume

@Suite("Conversas da Lumi: histórico com nome, arquivo e apagar")
struct ArquivoDeConversasTests {
    @Test("A primeira mensagem abre uma conversa nova, com o título tirado dela")
    func primeiraMensagemCriaConversa() {
        var arquivo = ArquivoDeConversas()
        let id = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "Onde gasto mais este mês?"), em: nil)
        #expect(arquivo.conversas.count == 1)
        #expect(arquivo.conversa(id)?.mensagens.count == 1)
        #expect(arquivo.conversa(id)?.tituloVisivel == "Onde gasto mais este mês?")
    }

    @Test("Um título muito comprido é cortado nas palavras, com reticências")
    func tituloComprido() {
        var arquivo = ArquivoDeConversas()
        let longo = "Quero saber quanto é que gastei em supermercado e restauração desde o início do ano passado"
        let id = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: longo), em: nil)
        let titulo = arquivo.conversa(id)?.tituloVisivel ?? ""
        #expect(titulo.count <= 41)
        #expect(titulo.hasSuffix("…"))
    }

    @Test("Mudar o nome fica; um nome vazio volta ao título automático")
    func renomear() {
        var arquivo = ArquivoDeConversas()
        let id = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "Dica para poupar"), em: nil)
        arquivo.renomear(id, para: "  Poupanças  ")
        #expect(arquivo.conversa(id)?.tituloVisivel == "Poupanças")
        arquivo.renomear(id, para: "   ")
        #expect(arquivo.conversa(id)?.tituloVisivel == "Dica para poupar")
    }

    @Test("Arquivar tira das ativas sem apagar; desarquivar devolve")
    func arquivar() {
        var arquivo = ArquivoDeConversas()
        let a = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "a"), em: nil)
        let b = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "b"), em: nil)
        arquivo.arquivar(a, true)
        #expect(arquivo.ativas.map(\.id) == [b])
        #expect(arquivo.arquivadas.map(\.id) == [a])
        arquivo.arquivar(a, false)
        #expect(arquivo.arquivadas.isEmpty)
    }

    @Test("As ativas vêm da mais recente para a mais antiga")
    func ordem() {
        var arquivo = ArquivoDeConversas()
        let antiga = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "antiga", data: .now.addingTimeInterval(-3600)), em: nil)
        let nova = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "nova"), em: nil)
        #expect(arquivo.ativas.map(\.id) == [nova, antiga])
        _ = arquivo.acrescentar(MensagemDaLumi(autor: .lumi, texto: "resposta"), em: antiga)
        #expect(arquivo.ativas.first?.id == antiga)
    }

    @Test("Apagar tira a conversa de vez")
    func apagar() {
        var arquivo = ArquivoDeConversas()
        let id = arquivo.acrescentar(MensagemDaLumi(autor: .pessoa, texto: "x"), em: nil)
        arquivo.apagar(id)
        #expect(arquivo.conversas.isEmpty)
    }

    @Test("O histórico guarda as conversas e lê a conversa antiga (de antes das conversas) como uma só")
    func guardarEMigrar() throws {
        let pasta = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        let antigas = [MensagemDaLumi(autor: .pessoa, texto: "Olá"), MensagemDaLumi(autor: .lumi, texto: "Olá!")]
        try JSONEncoder().encode(antigas).write(to: pasta.appending(path: "conversa.json"))

        let historico = HistoricoDaLumi(pasta: pasta)
        var arquivo = historico.carregar()
        #expect(arquivo.conversas.count == 1)
        #expect(arquivo.conversas.first?.mensagens.count == 2)

        arquivo.renomear(arquivo.conversas[0].id, para: "Primeira")
        historico.guardar(arquivo)
        #expect(!FileManager.default.fileExists(atPath: pasta.appending(path: "conversa.json").path()))
        #expect(historico.carregar().conversas.first?.tituloVisivel == "Primeira")
    }
}

import Foundation
import Testing
@testable import Lume

@Suite("Banco de documentos: ler o que foi digitalizado e encontrar quando se pede")
struct BancoDeDocumentosTests {
    private let calendario: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return c
    }()

    private func dia(_ a: Int, _ m: Int, _ d: Int) -> Date {
        calendario.date(from: DateComponents(year: a, month: m, day: d))!
    }

    // MARK: - Ler

    @Test("Uma fatura da EDP: tipo, entidade, data e total")
    func faturaEDP() {
        let texto = """
            EDP Comercial
            FATURA N.º FT 2025/123456
            Data de emissão: 14/03/2025
            Período de faturação: 10/02/2025 a 09/03/2025
            IVA 23% 8,12
            Total a pagar 43,87 €
            """
        let leitura = LeitorDeDocumentos.ler(texto, hoje: dia(2026, 10, 28), calendario: calendario)
        #expect(leitura.tipo == .fatura)
        #expect(leitura.entidade == "EDP")
        #expect(leitura.data == dia(2025, 3, 14))
        #expect(leitura.valor == Decimal(string: "43.87"))
        #expect(leitura.titulo(calendario: calendario, local: Locale(identifier: "pt_PT")) == "Fatura EDP · março de 2025")
    }

    @Test("O tipo mais específico ganha: recibo de vencimento não é um recibo qualquer")
    func tipos() {
        let hoje = dia(2026, 10, 28)
        #expect(LeitorDeDocumentos.ler("RECIBO DE VENCIMENTO Outubro 2026", hoje: hoje).tipo == .salario)
        #expect(LeitorDeDocumentos.ler("Apólice n.º 123 Fidelidade Seguro Automóvel", hoje: hoje).tipo == .seguro)
        #expect(LeitorDeDocumentos.ler("Contrato de arrendamento. Cláusula primeira", hoje: hoje).tipo == .contrato)
        #expect(LeitorDeDocumentos.ler("Declaração de IRS Modelo 3 Autoridade Tributária", hoje: hoje).tipo == .irs)
        #expect(LeitorDeDocumentos.ler("Extrato de conta IBAN PT50 saldo disponível", hoje: hoje).tipo == .extrato)
        #expect(LeitorDeDocumentos.ler("Certificado de garantia 3 anos Worten", hoje: hoje).tipo == .garantia)
        #expect(LeitorDeDocumentos.ler("uma folha qualquer sem nada", hoje: hoje).tipo == .outro)
    }

    @Test("Datas por extenso e ISO; datas impossíveis ou no futuro distante ignoram-se")
    func datas() {
        let hoje = dia(2026, 10, 28)
        #expect(LeitorDeDocumentos.ler("Lisboa, 5 de janeiro de 2024", hoje: hoje, calendario: calendario).data == dia(2024, 1, 5))
        #expect(LeitorDeDocumentos.ler("Emitido em 2025-07-31", hoje: hoje, calendario: calendario).data == dia(2025, 7, 31))
        #expect(LeitorDeDocumentos.ler("Válido até 31/12/2040", hoje: hoje, calendario: calendario).data == nil)
        #expect(LeitorDeDocumentos.ler("Ref 45/13/2025", hoje: hoje, calendario: calendario).data == nil)
    }

    @Test("Sem entidade conhecida, usa a primeira linha com cara de nome")
    func entidadeDesconhecida() {
        let leitura = LeitorDeDocumentos.ler("Clínica Dentária Sorriso\nRua do Ouro 12\nConsulta 60,00 €", hoje: dia(2026, 10, 28))
        #expect(leitura.entidade == "Clínica Dentária Sorriso")
        #expect(leitura.tipo == .saude)
    }

    // MARK: - Procurar

    private var fichas: [FichaDeDocumento] {
        [
            FichaDeDocumento(id: UUID(), titulo: "Fatura EDP · março 2025", tipo: .fatura, entidade: "EDP", data: dia(2025, 3, 14), valor: 43.87),
            FichaDeDocumento(id: UUID(), titulo: "Fatura EDP · abril 2025", tipo: .fatura, entidade: "EDP", data: dia(2025, 4, 12), valor: 51.2),
            FichaDeDocumento(id: UUID(), titulo: "Fatura MEO · março 2025", tipo: .fatura, entidade: "MEO", data: dia(2025, 3, 2), valor: 39.99),
            FichaDeDocumento(id: UUID(), titulo: "Contrato de arrendamento", tipo: .contrato, entidade: "Senhorio", data: dia(2023, 9, 1), valor: nil),
            FichaDeDocumento(id: UUID(), titulo: "Apólice auto", tipo: .seguro, entidade: "Fidelidade", data: dia(2025, 1, 10), valor: 310, texto: "seguro automovel matricula AA-00-BB"),
        ]
    }

    @Test("Entidade e mês: a fatura da EDP de março é a primeira")
    func porEntidadeEMes() {
        let r = PesquisaDeDocumentos.procurar("encontra a fatura da EDP de março", em: fichas, hoje: dia(2026, 10, 28), calendario: calendario)
        #expect(r.first?.titulo == "Fatura EDP · março 2025")
        #expect(!r.contains { $0.entidade == "MEO" })
    }

    @Test("Só o tipo: todos desse tipo, os mais recentes primeiro")
    func soTipo() {
        let r = PesquisaDeDocumentos.procurar("mostra-me as minhas faturas", em: fichas, hoje: dia(2026, 10, 28), calendario: calendario)
        #expect(r.map(\.entidade) == ["EDP", "EDP", "MEO"])
        #expect(r.first?.data == dia(2025, 4, 12))
    }

    @Test("Procura também no texto lido, sem acentos")
    func noTexto() {
        let r = PesquisaDeDocumentos.procurar("o documento do seguro do automóvel", em: fichas, hoje: dia(2026, 10, 28), calendario: calendario)
        #expect(r.first?.entidade == "Fidelidade")
    }

    @Test("Nada a ver: não devolve nada")
    func nada() {
        #expect(PesquisaDeDocumentos.procurar("o passaporte", em: fichas, hoje: dia(2026, 10, 28), calendario: calendario).isEmpty)
    }

    // MARK: - Intenção

    @Test("Pedidos de documentos vão para o banco de documentos", arguments: [
        "encontra a fatura da EDP de março",
        "Onde está o contrato da casa?",
        "mostra-me a apólice do seguro",
        "find my electricity invoice",
        "os meus documentos",
    ])
    func intencao(_ texto: String) {
        #expect(ClassificadorPorRegras.classificar(texto, subscricoes: [], hoje: dia(2026, 10, 28)) == .documentos(texto))
    }

    @Test("Gastos continuam a ser gastos")
    func gastosNaoSaoDocumentos() {
        #expect(ClassificadorPorRegras.classificar("onde gasto mais?", subscricoes: [], hoje: dia(2026, 10, 28)) == .gastos(.esteMes))
    }
}

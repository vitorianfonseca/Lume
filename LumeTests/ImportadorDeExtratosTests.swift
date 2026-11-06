import Foundation
import Testing
@testable import Lume

struct ImportadorDeExtratosTests {
    private var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return c
    }

    private func dia(_ dia: Int, _ mes: Int = 11) -> Date {
        calendario.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: 12))!
    }

    @Test("Extrato estilo CGD: linhas de cabeçalho do banco, débito e crédito separados")
    func debitoECredito() throws {
        let csv = """
        Conta;0123456789
        Data de consulta;06-11-2026

        Data mov.;Data valor;Descrição;Débito;Crédito;Saldo contabilístico
        03-11-2026;03-11-2026;COMPRA 4396 CONTINENTE LISBOA CONTACTLESS;23,40;;1.200,10
        04-11-2026;04-11-2026;TRF SALARIO NOVEMBRO;;1.450,00;2.650,10
        05-11-2026;05-11-2026;"PAG. SERV. EDP, COMERCIAL";45,12;;2.604,98
        """
        let linhas = try ImportadorDeExtratos.ler(csv, calendario: calendario)
        #expect(linhas.count == 3)
        #expect(linhas[0] == .init(data: dia(3), descricao: "Continente Lisboa", valor: Decimal(string: "23.40")!, tipo: .despesa))
        #expect(linhas[1].tipo == .receita)
        #expect(linhas[1].valor == 1450)
        #expect(linhas[2].descricao == "Serv. Edp, Comercial")
        #expect(linhas[2].valor == Decimal(string: "45.12")!)
    }

    @Test("Extrato estilo Revolut: vírgulas, datas ISO com hora, estado e valor com sinal")
    func revolut() throws {
        let csv = """
        Type,Product,Started Date,Completed Date,Description,Amount,Fee,Currency,State,Balance
        CARD_PAYMENT,Current,2026-11-02 08:14:03,2026-11-03 10:00:00,Pastelaria Aloma,-3.40,0.00,EUR,COMPLETED,96.60
        TOPUP,Current,2026-11-01 09:00:00,2026-11-01 09:00:01,Top-up by *1234,100.00,0.00,EUR,COMPLETED,100.00
        CARD_PAYMENT,Current,2026-11-04 20:00:00,,Uber,-12.00,0.00,EUR,REVERTED,96.60
        """
        let linhas = try ImportadorDeExtratos.ler(csv, calendario: calendario)
        #expect(linhas.count == 2)
        #expect(linhas[0].descricao == "Pastelaria Aloma")
        #expect(linhas[0].valor == Decimal(string: "3.40")!)
        #expect(linhas[0].tipo == .despesa)
        #expect(calendario.component(.hour, from: linhas[0].data) == 8)
        #expect(linhas[1].tipo == .receita)
    }

    @Test("Uma coluna de montante com sinal, à portuguesa")
    func montanteComSinal() throws {
        let csv = """
        Data;Descritivo;Montante
        01/11/26;MB WAY PARA JOANA;-15,00
        02/11/26;PINGO DOCE;-1.234,56
        """
        let linhas = try ImportadorDeExtratos.ler(csv, calendario: calendario)
        #expect(linhas.map(\.valor) == [15, Decimal(string: "1234.56")!])
        #expect(linhas[0].data == dia(1))
        #expect(linhas[0].descricao == "Way Para Joana")
    }

    @Test("Sem data e valor não há cabeçalho")
    func formatoDesconhecido() {
        #expect(throws: ImportadorDeExtratos.Erro.formatoDesconhecido) {
            try ImportadorDeExtratos.ler("nome;idade\nAna;30", calendario: calendario)
        }
    }

    @Test("Os números em todas as formas habituais")
    func numeros() {
        #expect(ImportadorDeExtratos.numero("1.234,56 €") == Decimal(string: "1234.56"))
        #expect(ImportadorDeExtratos.numero("1,234.56") == Decimal(string: "1234.56"))
        #expect(ImportadorDeExtratos.numero("12,5") == Decimal(string: "12.5"))
        #expect(ImportadorDeExtratos.numero("-3.40") == Decimal(string: "-3.40"))
        #expect(ImportadorDeExtratos.numero("40,00-") == -40)
        #expect(ImportadorDeExtratos.numero("\u{2212}7,10") == Decimal(string: "-7.10"))
        #expect(ImportadorDeExtratos.numero("1.500") == 1500)
        #expect(ImportadorDeExtratos.numero("EUR") == nil)
    }

    @Test("O texto em Windows-1252 também se lê")
    func codificacao() throws {
        let csv = "Data;Descrição;Montante\n03-11-2026;FARMÁCIA;-9,99"
        let dados = csv.data(using: .windowsCP1252)!
        let linhas = try ImportadorDeExtratos.ler(dados, calendario: calendario)
        #expect(linhas.first?.descricao == "Farmácia")
    }

    @Test("Já registado pelo Apple Pay: mesmo valor, nome parecido, até 3 dias")
    func duplicados() {
        let linha = ImportadorDeExtratos.Linha(data: dia(5), descricao: "Continente Lisboa", valor: 23.4, tipo: .despesa)
        let applePay = ImportadorDeExtratos.Existente(data: dia(3), titulo: "Continente", valor: 23.4, tipo: .despesa)
        #expect(ImportadorDeExtratos.eDuplicado(linha, entre: [applePay], calendario: calendario))

        // Outro nome, dias diferentes: são compras diferentes.
        let outra = ImportadorDeExtratos.Existente(data: dia(4), titulo: "Pingo Doce", valor: 23.4, tipo: .despesa)
        #expect(!ImportadorDeExtratos.eDuplicado(linha, entre: [outra], calendario: calendario))

        // No mesmo dia e com o mesmo valor, conta mesmo com outro nome.
        let mesmoDia = ImportadorDeExtratos.Existente(data: dia(5), titulo: "Compras", valor: 23.4, tipo: .despesa)
        #expect(ImportadorDeExtratos.eDuplicado(linha, entre: [mesmoDia], calendario: calendario))

        // Longe demais.
        let antiga = ImportadorDeExtratos.Existente(data: dia(1), titulo: "Continente", valor: 23.4, tipo: .despesa)
        #expect(!ImportadorDeExtratos.eDuplicado(linha, entre: [antiga], calendario: calendario))
    }
}

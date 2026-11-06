import Foundation
import Testing
@testable import Lume

struct LeitorDeAlertasTests {
    @Test("Compra com cartão: valor, loja e despesa", arguments: [
        ("Caixa: Compra de 23,40 EUR no cartao 1234 em CONTINENTE LISBOA a 06/11 14:03.", "23.40", "Continente Lisboa"),
        ("Millennium bcp: Compra de 12,50 EUR em PINGO DOCE com o cartao ...1234. Saldo disponivel: 1.204,10 EUR", "12.50", "Pingo Doce"),
        ("Santander: Movimento a debito de 9,99€ no cartão 1234 em NETFLIX.COM", "9.99", "Netflix.Com"),
        ("NB: Pagamento de 45,12 EUR a EDP COMERCIAL.", "45.12", "Edp Comercial"),
        ("MB WAY: Enviou 15,00 EUR para JOANA SILVA", "15", "Joana Silva"),
        ("Compra efetuada no valor de EUR 1.234,56 em WORTEN", "1234.56", "Worten"),
    ])
    func compras(texto: String, valor: String, loja: String) {
        let alerta = LeitorDeAlertas.ler(texto)
        #expect(alerta?.valor == Decimal(string: valor))
        #expect(alerta?.tipo == .despesa)
        #expect(alerta?.loja == loja)
    }

    @Test("Dinheiro que entra é receita, e quem pagou é a loja")
    func receitas() {
        let transferencia = LeitorDeAlertas.ler("Transferencia recebida de 1.450,00 EUR de EMPRESA EXEMPLO LDA.")
        #expect(transferencia?.tipo == .receita)
        #expect(transferencia?.valor == 1450)
        #expect(transferencia?.loja == "Empresa Exemplo Lda")

        let mbway = LeitorDeAlertas.ler("MB WAY: Recebeu 20,00 EUR de JOAO")
        #expect(mbway?.tipo == .receita)
        #expect(mbway?.loja == "Joao")
    }

    @Test("O saldo não é o valor do movimento")
    func saldo() {
        let alerta = LeitorDeAlertas.ler("Saldo disponivel 830,00 EUR. Compra de 4,20 EUR em PADARIA")
        #expect(alerta?.valor == Decimal(string: "4.20"))
    }

    @Test("Códigos, recusas e mensagens sem valor ficam de fora", arguments: [
        "O seu codigo de autenticacao e 123456. Valor 23,40 EUR.",
        "Compra de 50,00 EUR em LOJA recusada.",
        "O seu cartao 1234 foi ativado.",
    ])
    func ignorados(texto: String) {
        #expect(LeitorDeAlertas.ler(texto) == nil)
    }

    @Test("O SMS e o email do mesmo movimento só contam uma vez")
    func duplicados() {
        let agora = Date(timeIntervalSince1970: 1_800_000_000)
        let alerta = LeitorDeAlertas.Alerta(valor: 12.5, tipo: .despesa, loja: "Pingo Doce")
        let ha5min = LeitorDeAlertas.Recente(valor: 12.5, tipo: .despesa, data: agora.addingTimeInterval(-300))
        let ontem = LeitorDeAlertas.Recente(valor: 12.5, tipo: .despesa, data: agora.addingTimeInterval(-86_400))
        #expect(LeitorDeAlertas.eDuplicado(alerta, agora: agora, entre: [ha5min]))
        #expect(!LeitorDeAlertas.eDuplicado(alerta, agora: agora, entre: [ontem]))
    }
}

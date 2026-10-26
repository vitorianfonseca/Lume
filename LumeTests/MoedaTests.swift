import Foundation
import Testing
@testable import Lume

@Suite("Moeda: a escolhida e a da região")
struct MoedaTests {
    private let pt = Locale(identifier: "pt_PT")
    private let us = Locale(identifier: "en_US")
    private let gb = Locale(identifier: "en_GB")

    @Test("Sem escolha, usa a moeda da região do iPhone")
    func padraoPelaRegiao() {
        #expect(Moeda.codigo(escolhido: nil, localidade: pt) == "EUR")
        #expect(Moeda.codigo(escolhido: nil, localidade: gb) == "GBP")
        #expect(Moeda.codigo(escolhido: "", localidade: us) == "USD")
        #expect(Moeda.codigo(escolhido: "BRL", localidade: pt) == "BRL")
    }

    @Test("Em pt-PT escreve como o design: espaço nos milhares e € no fim")
    func formatoPortugues() {
        #expect(FormatadorDeMoeda.texto(1092.9, codigo: "EUR", localidade: pt) == "1\u{00A0}092,90\u{00A0}€")
        #expect(FormatadorDeMoeda.texto(-44.05, codigo: "EUR", localidade: pt) == "\u{2212}44,05\u{00A0}€")
    }

    @Test("Noutras regiões segue as convenções delas")
    func formatoAmericano() {
        #expect(FormatadorDeMoeda.texto(1092.9, codigo: "USD", localidade: us) == "$1,092.90")
        #expect(FormatadorDeMoeda.texto(3.4, codigo: "GBP", localidade: gb) == "£3.40")
    }

    @Test("O símbolo vai para o lado certo em números sem moeda")
    func simboloNoLadoCerto() {
        #expect(FormatadorDeMoeda.comSimbolo("121 / 160", codigo: "EUR", localidade: pt) == "121 / 160\u{00A0}€")
        #expect(FormatadorDeMoeda.comSimbolo("121 / 160", codigo: "USD", localidade: us) == "$121 / 160")
    }

    @Test("Ler o que a pessoa escreve, com vírgula ou ponto")
    func lerValores() throws {
        let estrategia = FormatoDeEuros.Estrategia()
        #expect(try estrategia.parse("1 450,5 €") == Decimal(string: "1450.5"))
        #expect(try estrategia.parse("$12.50") == Decimal(string: "12.5"))
        #expect(try estrategia.parse("1,234.56") == Decimal(string: "1234.56"))
    }

    @Test("Um só separador com três dígitos: decide a região se é decimal ou milhares")
    func separadorAmbiguo() throws {
        let emPortugal = FormatoDeEuros.Estrategia(localidade: pt)
        let nosEUA = FormatoDeEuros.Estrategia(localidade: us)
        #expect(try emPortugal.parse("1.500") == 1500)
        #expect(try emPortugal.parse("1,234") == Decimal(string: "1.234"))
        #expect(try nosEUA.parse("¥1,092") == 1092)
        #expect(try nosEUA.parse("1.250") == Decimal(string: "1.25"))
    }
}

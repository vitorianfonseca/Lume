import Foundation
import Testing
@testable import Lume

@Suite("Formatador de moeda: inteiros, sinal e leitura")
struct FormatadorDeMoedaTests {
    private let pt = Locale(identifier: "pt_PT")

    @Test("Inteiros agrupados a cada três dígitos, sem decimais")
    func inteirosAgrupados() {
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(441) == "441")
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(2100) == "2\u{00A0}100")
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(1234567) == "1\u{00A0}234\u{00A0}567")
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(Decimal(string: "1999.99")!) == "1\u{00A0}999")
    }

    @Test("Negativos também agrupados, com o sinal de menos tipográfico")
    func inteirosNegativos() {
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(-44) == "\u{2212}44")
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(-2100) == "\u{2212}2\u{00A0}100")
        #expect(FormatadorDeMoeda.textoInteiroAgrupado(-123456) == "\u{2212}123\u{00A0}456")
    }

    @Test("Valores grandes em pt-PT: espaço nos milhares abaixo de 10 000")
    func milharesEmPortugal() {
        #expect(FormatadorDeMoeda.texto(1000, codigo: "EUR", localidade: pt) == "1\u{00A0}000,00\u{00A0}€")
        #expect(FormatadorDeMoeda.texto(12.5, codigo: "EUR", localidade: pt) == "12,50\u{00A0}€")
    }

    @Test("Ler negativos e campos vazios")
    func lerNegativosEVazios() throws {
        let estrategia = FormatoDeEuros.Estrategia(localidade: pt)
        #expect(try estrategia.parse("-12,50 €") == Decimal(string: "-12.5"))
        #expect(try estrategia.parse("\u{2212}3") == -3)
        #expect(try estrategia.parse("") == .zero)
        #expect(try estrategia.parse("€") == .zero)
    }

    @Test("Campo de valor: milhares agrupados com ou sem cêntimos, e lidos de volta")
    func campoDeValorAgrupado() throws {
        #expect(FormatadorDeMoeda.textoSimples(1500) == "1\u{00A0}500")
        #expect(FormatadorDeMoeda.textoSimples(Decimal(string: "1500.5")!) == "1\u{00A0}500,50")
        #expect(FormatadorDeMoeda.textoSimples(441) == "441")
        #expect(FormatadorDeMoeda.textoSimples(-2100) == "\u{2212}2\u{00A0}100")

        let estrategia = FormatoDeEuros.Estrategia(localidade: pt)
        #expect(try estrategia.parse(FormatadorDeMoeda.textoSimples(1500)) == 1500)
        #expect(try estrategia.parse(FormatadorDeMoeda.textoSimples(-2100)) == -2100)
        #expect(try estrategia.parse(FormatadorDeMoeda.textoSimples(Decimal(string: "1500.5")!)) == Decimal(string: "1500.5"))
    }

    @Test("Ler milhares à portuguesa com vários separadores")
    func lerMilhares() throws {
        let estrategia = FormatoDeEuros.Estrategia(localidade: pt)
        #expect(try estrategia.parse("1.234.567") == 1234567)
        #expect(try estrategia.parse("1.234,56") == Decimal(string: "1234.56"))
    }

    @Test("Para o VoiceOver: euros e cêntimos por extenso em pt-PT")
    func faladoEmEuros() {
        #expect(FormatadorDeMoeda.falado(Decimal(string: "15.70")!, codigo: "EUR", localidade: pt) == "quinze euros e setenta cêntimos")
        #expect(FormatadorDeMoeda.falado(44, codigo: "EUR", localidade: pt) == "quarenta e quatro euros")
        #expect(FormatadorDeMoeda.falado(1000, codigo: "EUR", localidade: pt) == "mil euros")
    }

    @Test("Singular em um euro e um cêntimo")
    func faladoSingular() {
        #expect(FormatadorDeMoeda.falado(1, codigo: "EUR", localidade: pt) == "um euro")
        #expect(FormatadorDeMoeda.falado(Decimal(string: "1.01")!, codigo: "EUR", localidade: pt) == "um euro e um cêntimo")
        #expect(FormatadorDeMoeda.falado(Decimal(string: "0.01")!, codigo: "EUR", localidade: pt) == "zero euros e um cêntimo")
    }

    @Test("Negativos lidos com \"menos\" e sem sinal")
    func faladoNegativo() {
        #expect(FormatadorDeMoeda.falado(Decimal(string: "-44.05")!, codigo: "EUR", localidade: pt) == "menos quarenta e quatro euros e cinco cêntimos")
    }

    @Test("Fora do euro ou do português, lê o texto formatado")
    func faladoFallback() {
        let inglês = Locale(identifier: "en_US")
        #expect(FormatadorDeMoeda.falado(12.5, codigo: "USD", localidade: pt) == FormatadorDeMoeda.texto(12.5, codigo: "USD", localidade: pt))
        #expect(FormatadorDeMoeda.falado(12.5, codigo: "EUR", localidade: inglês) == FormatadorDeMoeda.texto(12.5, codigo: "EUR", localidade: inglês))
    }
}

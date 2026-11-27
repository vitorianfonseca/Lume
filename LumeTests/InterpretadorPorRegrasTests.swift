import Testing
import Foundation
@testable import Lume

struct InterpretadorPorRegrasTests {

    private let interpretador = InterpretadorPorRegras()
    private let categorias = ["Supermercado", "Restauração", "Transportes", "Casa", "Subscrições", "Saúde", "Lazer"]

    private let calendario: Calendar = {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendario
    }()

    // 21 de abril de 2026, ao meio-dia — referência fixa para os testes.
    private var hoje: Date {
        calendario.date(from: DateComponents(year: 2026, month: 4, day: 21, hour: 12))!
    }

    private func eur(_ texto: String) -> Decimal {
        Decimal(string: texto, locale: Locale(identifier: "en_US_POSIX"))!
    }

    @Test("'gastei 12,50 no almoço' — valor com vírgula e categoria por palavra-chave")
    func almoco() async throws {
        let proposta = try await interpretador.interpretar("gastei 12,50 no almoço", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur("12.50"))
        #expect(proposta.tipo == .despesa)
        #expect(proposta.descricao == "Almoço")
        #expect(proposta.nomeDaCategoria == "Restauração")
        #expect(calendario.isDate(proposta.data, inSameDayAs: hoje))
    }

    @Test("'uber 8€ ontem' — data relativa resolvida em Swift, loja reconhecida")
    func uberOntem() async throws {
        let proposta = try await interpretador.interpretar("uber 8€ ontem", categorias: categorias, hoje: hoje)

        let ontem = calendario.date(byAdding: .day, value: -1, to: hoje)!
        #expect(proposta.valor == eur("8"))
        #expect(proposta.loja == "Uber")
        #expect(proposta.nomeDaCategoria == "Transportes")
        #expect(calendario.isDate(proposta.data, inSameDayAs: ontem))
    }

    @Test("'recebi o salário 1450' — reconhecido como receita")
    func salario() async throws {
        let proposta = try await interpretador.interpretar("recebi o salário 1450", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur("1450"))
        #expect(proposta.tipo == .receita)
        #expect(proposta.descricao == "Salário")
    }

    @Test("'café 80 cêntimos' — cêntimos convertidos para euros em Swift")
    func cafeEmCentimos() async throws {
        let proposta = try await interpretador.interpretar("café 80 cêntimos", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur("0.80"))
        #expect(proposta.nomeDaCategoria == "Restauração")
    }

    @Test("A categoria devolvida existe sempre na lista — nunca é inventada")
    func categoriaNuncaInventada() async throws {
        // Lista sem "Restauração": a palavra "almoço" não pode produzir categoria.
        let proposta = try await interpretador.interpretar("almoço 12,50", categorias: ["Casa"], hoje: hoje)

        #expect(proposta.nomeDaCategoria == nil)
    }

    @Test("Texto sem valor lança erro em vez de adivinhar")
    func textoSemValor() async {
        await #expect(throws: ErroDeInterpretacao.self) {
            _ = try await interpretador.interpretar("almocei muito bem", categorias: categorias, hoje: hoje)
        }
    }

    @Test(
        "O resolutor converte datas relativas e explícitas",
        arguments: [("hoje", 0), ("ontem", -1), ("anteontem", -2)]
    )
    func resolutorDeDatasRelativas(texto: String, deslocacao: Int) {
        let esperada = calendario.date(byAdding: .day, value: deslocacao, to: hoje)!
        let resolvida = ResolutorDeDatas.resolver(texto, emRelacaoA: hoje, calendario: calendario)

        #expect(calendario.isDate(resolvida, inSameDayAs: esperada))
    }

    @Test("O resolutor aceita datas explícitas e rejeita impossíveis")
    func resolutorDeDatasExplicitas() {
        let iso = ResolutorDeDatas.resolver("2026-04-03", emRelacaoA: hoje, calendario: calendario)
        #expect(calendario.dateComponents([.year, .month, .day], from: iso) == DateComponents(year: 2026, month: 4, day: 3))

        let portuguesa = ResolutorDeDatas.resolver("3/4", emRelacaoA: hoje, calendario: calendario)
        #expect(calendario.isDate(portuguesa, inSameDayAs: iso))

        // 31/02 não existe: volta a "hoje" em vez de inventar.
        let impossivel = ResolutorDeDatas.resolver("31/2", emRelacaoA: hoje, calendario: calendario)
        #expect(calendario.isDate(impossivel, inSameDayAs: hoje))
    }

    @Test("Sem ano, 'DD/MM' é a data mais próxima de hoje: em janeiro, '30/12' é do ano passado")
    func resolutorDeDatasSemAno() {
        let janeiro = calendario.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 12))!
        let dezembro = ResolutorDeDatas.resolver("30/12", emRelacaoA: janeiro, calendario: calendario)
        #expect(calendario.dateComponents([.year, .month, .day], from: dezembro) == DateComponents(year: 2025, month: 12, day: 30))

        // Com o ano escrito, vale o que está escrito.
        let comAno = ResolutorDeDatas.resolver("30/12/2026", emRelacaoA: janeiro, calendario: calendario)
        #expect(calendario.component(.year, from: comAno) == 2026)

        // Uma data do mês que vem continua a ser deste ano.
        let maio = ResolutorDeDatas.resolver("2/5", emRelacaoA: hoje, calendario: calendario)
        #expect(calendario.dateComponents([.year, .month, .day], from: maio) == DateComponents(year: 2026, month: 5, day: 2))
    }

    @Test(
        "A data escrita na frase ('3/4') dá o dia, não o valor, e sai da descrição",
        arguments: ["jantar 3/4 25", "3/4 jantar 25", "jantar 25€ a 3/4", "jantar 25 em 03/04/2026"]
    )
    func dataEscritaNaFrase(frase: String) async throws {
        let proposta = try await interpretador.interpretar(frase, categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur("25"))
        #expect(proposta.descricao == "Jantar")
        #expect(calendario.dateComponents([.year, .month, .day], from: proposta.data) == DateComponents(year: 2026, month: 4, day: 3))
    }

    @Test(
        "A data dita por palavras ('3 de abril', 'April 3') dá o dia, não o valor",
        arguments: ["jantar 3 de abril 25", "jantar 25 a 3 abril", "April 3 dinner 25", "dinner 25 on 3 April 2026"]
    )
    func dataPorExtenso(frase: String) async throws {
        let proposta = try await interpretador.interpretar(frase, categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur("25"))
        #expect(calendario.dateComponents([.year, .month, .day], from: proposta.data) == DateComponents(year: 2026, month: 4, day: 3))
        #expect(!proposta.descricao.contains("3"))
    }

    @Test(
        "'há 2 dias' e '2 days ago' recuam dois dias e o 2 não é o valor",
        arguments: ["jantar há 2 dias 25", "jantar 25 há 2 dias", "dinner 25 2 days ago"]
    )
    func haNDias(frase: String) async throws {
        let proposta = try await interpretador.interpretar(frase, categorias: categorias, hoje: hoje)
        let esperado = calendario.date(byAdding: .day, value: -2, to: hoje)!

        #expect(proposta.valor == eur("25"))
        #expect(calendario.isDate(proposta.data, inSameDayAs: esperado))
    }

    @Test("'março' e 'maio' sem dia à frente não mudam nada")
    func mesesSemDia() async throws {
        let proposta = try await interpretador.interpretar("renda de março 600", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur("600"))
        #expect(calendario.isDate(proposta.data, inSameDayAs: hoje))
    }

    @Test("'1/2 kg de queijo 4,50' e '15/40' não são datas")
    func fracoesNaoSaoDatas() async throws {
        let queijo = try await interpretador.interpretar("1/2 kg de queijo 4,50", categorias: categorias, hoje: hoje)
        let impossivel = try await interpretador.interpretar("rifa 15/40 2€", categorias: categorias, hoje: hoje)

        #expect(queijo.valor == eur("4.50"))
        #expect(calendario.isDate(queijo.data, inSameDayAs: hoje))
        #expect(impossivel.valor == eur("2"))
        #expect(calendario.isDate(impossivel.data, inSameDayAs: hoje))
    }

    @Test("Talão: a loja chega para sugerir a categoria")
    func sugestaoPelaLoja() {
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "PINGO DOCE", entre: categorias) == "Supermercado")
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "Galp Benfica", entre: categorias) == "Transportes")
    }

    @Test("Roupa só é sugerida quando a categoria existe")
    func sugestaoDeRoupa() {
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "zara casaco 49", entre: categorias + ["Roupa"]) == "Roupa")
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "zara casaco 49", entre: categorias) == nil)
    }

    @Test("A palavra-chave tem de começar a palavra: 'prenda' não é 'renda', 'torrent' não é 'rent'")
    func palavrasChaveNoInicioDaPalavra() async throws {
        let todas = categorias + ["Roupa"]
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "prenda para a mãe 30", entre: todas) == nil)
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "torrent box 15", entre: todas) == nil)
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "address book 9", entre: todas) == nil)
        // Plurais e derivados continuam a contar.
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "2 livros 31", entre: todas) == "Lazer")
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "pequeno-almoço 6", entre: todas) == "Restauração")
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "hipermercado 54", entre: todas) == "Supermercado")
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "WWW.CONTINENTE.PT", entre: todas) == "Supermercado")

        // Palavras curtas só valem inteiras: "passeio" não é "passe".
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "passeio de barco 25", entre: todas + ["Transportes"]) == nil)
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "3 metros de tecido 12", entre: todas + ["Transportes"]) == nil)
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "passe 40", entre: todas + ["Transportes"]) == "Transportes")
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "metro 1,80", entre: todas + ["Transportes"]) == "Transportes")

        // O mesmo para as lojas: "próprio" não é a Prio.
        let proposta = try await interpretador.interpretar("seguro próprio 40", categorias: todas, hoje: hoje)
        #expect(proposta.loja == nil)
    }

    @Test("Sem pistas, não inventa categoria")
    func semSugestao() {
        #expect(InterpretadorPorRegras.sugerirCategoria(para: "coisa 12", entre: categorias) == nil)
    }

    // MARK: - Valores

    @Test(
        "Lê o valor como se escreve: milhares, vírgula, '3€50' e o número junto ao €",
        arguments: [
            ("recebi 1.200 de salário", "1200"),
            ("renda 1.234,56", "1234.56"),
            ("got paid 1,200", "1200"),
            ("salary 2,450.75", "2450.75"),
            ("café 1,20", "1.20"),
            ("spent 12.50 on lunch", "12.50"),
            ("bica 3€50", "3.50"),
            ("2 cafés 3,20€", "3.20"),
            ("3 bilhetes cinema 21 euros", "21"),
            ("gasolina €45", "45"),
            ("gasolina 50€ 12 litros", "50"),
            ("dia 3 jantar 25", "25"),
            // Como se diz em voz alta: euros e cêntimos somam-se.
            ("almoço 12 euros e 50 cêntimos", "12.50"),
            ("almoço 12 euros e 50", "12.50"),
            ("café 1 euro e 5 cêntimos", "1.05"),
            ("renda 1.200 euros e 50 cêntimos", "1200.50"),
            ("bica 2€ e 10 cêntimos", "2.10"),
            ("lunch 12 euros and 50 cents", "12.50"),
            ("coffee 80 cents", "0.80"),
            // Outra coisa depois do "e" não são cêntimos.
            ("jantar 20 euros e 3 cafés", "20"),
            ("almoço 12 euros e 30 euros de gasolina", "12"),
            ("fita 20 centímetros 3€", "3"),
        ]
    )
    func valores(frase: String, esperado: String) async throws {
        let proposta = try await interpretador.interpretar(frase, categorias: categorias, hoje: hoje)

        #expect(proposta.valor == eur(esperado))
    }

    @Test("Os números do valor não ficam na descrição")
    func descricaoSemValor() async throws {
        let milhares = try await interpretador.interpretar("renda 1.234,56", categorias: categorias, hoje: hoje)
        let partido = try await interpretador.interpretar("bica 3€50", categorias: categorias, hoje: hoje)

        let porExtenso = try await interpretador.interpretar("almoço 12 euros e 50 cêntimos", categorias: categorias, hoje: hoje)
        let emIngles = try await interpretador.interpretar("coffee 80 cents", categorias: categorias, hoje: hoje)

        #expect(milhares.descricao == "Renda")
        #expect(partido.descricao == "Bica")
        #expect(porExtenso.descricao == "Almoço")
        #expect(emIngles.descricao == "Coffee")
    }

    // MARK: - Dias da semana e do mês

    // 21 de abril de 2026 é uma terça-feira.

    @Test(
        "O resolutor percebe dias da semana: o mais recente até hoje",
        arguments: [
            ("sexta", 17), ("na sexta", 17), ("sexta-feira", 17), ("sábado", 18), ("domingo", 19),
            ("segunda", 20), ("terça", 21), ("quarta", 15), ("friday", 17), ("last monday", 20),
        ]
    )
    func resolutorDeDiasDaSemana(texto: String, dia: Int) {
        let resolvida = ResolutorDeDatas.resolver(texto, emRelacaoA: hoje, calendario: calendario)

        #expect(calendario.dateComponents([.month, .day], from: resolvida) == DateComponents(month: 4, day: dia))
    }

    @Test("'dia N' é o dia N mais recente: deste mês, ou do anterior se ainda não chegou")
    func resolutorDeDiaDoMes() {
        let passado = ResolutorDeDatas.resolver("dia 3", emRelacaoA: hoje, calendario: calendario)
        let futuro = ResolutorDeDatas.resolver("dia 28", emRelacaoA: hoje, calendario: calendario)
        let impossivel = ResolutorDeDatas.resolver("dia 31", emRelacaoA: hoje, calendario: calendario)

        #expect(calendario.dateComponents([.month, .day], from: passado) == DateComponents(month: 4, day: 3))
        #expect(calendario.dateComponents([.month, .day], from: futuro) == DateComponents(month: 3, day: 28))
        #expect(calendario.dateComponents([.month, .day], from: impossivel) == DateComponents(month: 3, day: 31))
    }

    @Test("'jantar sexta 20' — dia da semana na frase, fora da descrição")
    func jantarDeSexta() async throws {
        let proposta = try await interpretador.interpretar("jantar na sexta 20", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == 20)
        #expect(proposta.descricao == "Jantar")
        #expect(calendario.dateComponents([.month, .day], from: proposta.data) == DateComponents(month: 4, day: 17))
    }

    @Test("'dia 3 jantar 25' — o dia não é o valor nem fica na descrição")
    func jantarDoDia3() async throws {
        let proposta = try await interpretador.interpretar("dia 3 jantar 25", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == 25)
        #expect(proposta.descricao == "Jantar")
        #expect(calendario.dateComponents([.month, .day], from: proposta.data) == DateComponents(month: 4, day: 3))
    }

    @Test("'segunda mão' e 'quinta do lago' não são datas")
    func diasQueNaoSaoDatas() async throws {
        let roupa = try await interpretador.interpretar("casaco em segunda mão 15", categorias: categorias, hoje: hoje)
        let quinta = try await interpretador.interpretar("almoço quinta do lago 30", categorias: categorias, hoje: hoje)

        #expect(calendario.isDate(roupa.data, inSameDayAs: hoje))
        #expect(roupa.descricao == "Casaco segunda mão")
        #expect(calendario.isDate(quinta.data, inSameDayAs: hoje))
    }

    // MARK: - Em inglês

    @Test("'spent 12.50 on lunch yesterday' — inglês: data, descrição e categoria")
    func almocoEmIngles() async throws {
        let proposta = try await interpretador.interpretar("spent 12.50 on lunch yesterday", categorias: categorias, hoje: hoje)

        let ontem = calendario.date(byAdding: .day, value: -1, to: hoje)!
        #expect(proposta.valor == eur("12.50"))
        #expect(proposta.tipo == .despesa)
        #expect(proposta.descricao == "Lunch")
        #expect(proposta.nomeDaCategoria == "Restauração")
        #expect(calendario.isDate(proposta.data, inSameDayAs: ontem))
    }

    @Test("'got my salary 1450' — inglês: receita")
    func salarioEmIngles() async throws {
        let proposta = try await interpretador.interpretar("got my salary 1450", categorias: categorias, hoje: hoje)

        #expect(proposta.valor == 1450)
        #expect(proposta.tipo == .receita)
        #expect(proposta.descricao == "Salary")
    }

    @Test("'groceries 23.41 the day before yesterday' — inglês: anteontem e supermercado")
    func comprasEmIngles() async throws {
        let proposta = try await interpretador.interpretar("groceries 23.41 the day before yesterday", categorias: categorias, hoje: hoje)

        let anteontem = calendario.date(byAdding: .day, value: -2, to: hoje)!
        #expect(proposta.nomeDaCategoria == "Supermercado")
        #expect(proposta.descricao == "Groceries")
        #expect(calendario.isDate(proposta.data, inSameDayAs: anteontem))
    }
}

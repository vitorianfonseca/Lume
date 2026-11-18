import Foundation
import Testing
@testable import Lume

/// O pacote de Portugal tal como vai na app: fontes oficiais, perguntas
/// coerentes e os parâmetros de que os simuladores precisam.
@Suite("Pacote PT")
struct PacotePTTests {
    private typealias A = AjudantesDeDireitos

    static let dominiosOficiais = [
        "portaldasfinancas.gov.pt", "seg-social.pt", "gov.pt", "portaldahabitacao.pt",
        "bportugal.pt", "igcp.pt", "dre.pt", "diariodarepublica.pt", "iefp.pt",
        "erse.pt", "anacom.pt", "anacom-consumidor.pt", "consumidor.gov.pt", "europa.eu",
        // Procuradoria-Geral Regional de Lisboa (Ministério Público): os
        // códigos consolidados, legíveis sem JavaScript.
        "pgdlisboa.pt",
    ]

    private var pacote: PacoteDePais {
        get throws { try CarregadorDePacote.portugal.get() }
    }

    private static func oficial(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return dominiosOficiais.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    private func confirmadas(_ p: PacoteDePais) -> [(id: String, fontes: [Fonte])] {
        p.direitos.filter { $0.estado == .confirmada }.map { ($0.id, $0.fontes) }
            + p.verificacoes.filter { $0.estado == .confirmada }.map { ($0.id, $0.fontes) }
            + p.prazos.filter { $0.estado == .confirmada }.map { ($0.id, $0.fontes) }
            + p.guias.filter { $0.estado == .confirmada }.map { ($0.id, $0.fontes) }
    }

    @Test("Toda a regra confirmada tem pelo menos uma fonte oficial")
    func todasAsRegrasConfirmadasTemFonteOficial() throws {
        let p = try pacote
        let regras = confirmadas(p)
        #expect(regras.count >= 40)
        let semFonte = regras.filter { !$0.fontes.contains { Self.oficial($0.url) } }.map(\.id)
        #expect(semFonte.isEmpty, "Sem fonte oficial: \(semFonte)")
    }

    @Test("As condições só usam perguntas que existem (ou a idade, derivada)")
    func todasAsCondicoesUsamPerguntasExistentes() throws {
        let p = try pacote
        let ids = Set(p.perguntas.map(\.id)).union(["idade"])
        var campos = Set<String>()
        for d in p.direitos {
            campos.formUnion(d.condicao.campos)
            d.quase.forEach { campos.formUnion($0.condicao.campos) }
            if let futuro = d.futuro { campos.formUnion(futuro.campos) }
        }
        p.perguntas.compactMap(\.mostrarSe).forEach { campos.formUnion($0.campos) }
        p.verificacoes.compactMap(\.mostrarSe).forEach { campos.formUnion($0.campos) }
        p.prazos.compactMap(\.mostrarSe).forEach { campos.formUnion($0.campos) }
        #expect(campos.subtracting(ids).isEmpty, "Campos sem pergunta: \(campos.subtracting(ids).sorted())")
    }

    @Test("Os parâmetros que os simuladores leem existem")
    func parametrosUsadosExistem() throws {
        let p = try pacote
        let chaves = [
            "atividade.coeficienteServicos", "ss.independente.baseIncidencia", "ss.independente.taxa",
            "irs.escalao.1.limite", "irs.escalao.1.taxa",
            "irc.taxaPME", "irc.limitePME", "irc.taxaNormal",
            "imt.jovem.limiteIsencaoTotal", "imt.jovem.idadeMaxima",
            "irs.saude.taxa", "irs.educacao.taxa", "irs.rendas.taxa", "irs.gerais.taxa", "irs.ivaFatura.taxa",
        ]
        let faltam = chaves.filter { p.parametros[$0] == nil }
        #expect(faltam.isEmpty, "Faltam: \(faltam)")
        // Os escalões do IRS fecham: o último não tem limite.
        let entrada = EntradaDeAtividade(faturacaoAnual: 20_000, despesasAnuais: 0, primeiroAno: false)
        #expect(SimuladorDeAtividade.recibosVerdes(entrada, parametros: p.parametros) != nil)
        #expect(SimuladorDeAtividade.sociedade(entrada, parametros: p.parametros) != nil)
    }

    @Test("Uma pessoa de 27 anos, por conta de outrem, a arrendar com contrato registado, tem IRS Jovem e Porta 65 Jovem")
    func perfilJovemArrendatario() throws {
        let p = try pacote
        var r = Respostas()
        r["dataDeNascimento"] = .data(A.data(1999, 5, 10))
        r["residenteEmPortugal"] = .booleano(true)
        r["situacao"] = .texto("contaDeOutrem")
        r["habitacao"] = .texto("arrendada")
        r["contratoRegistado"] = .booleano(true)
        r["estadoCivil"] = .texto("solteiro")
        r["temDependentes"] = .booleano(false)
        r["rendimentoMensalEscalao"] = .texto("1000a1500")

        let resultado = MotorDeDireitos.avaliar(p, respostas: r, hoje: A.data(2026, 10, 25), calendario: A.calendario)
        let ids = resultado.temDireito.map(\.id)
        #expect(ids.contains("irsJovem"), "temDireito: \(ids)")
        #expect(ids.contains("porta65Jovem"), "temDireito: \(ids)")
    }

    @Test("Quem já tem casa não vê os apoios da primeira casa, mesmo com uma resposta antiga")
    func donoDeCasaSemApoiosDePrimeiraCasa() throws {
        let p = try pacote
        var r = Respostas()
        r["dataDeNascimento"] = .data(A.data(1996, 1, 10))
        r["residenteEmPortugal"] = .booleano(true)
        r["habitacao"] = .texto("propria")
        r["primeiraHabitacao"] = .booleano(true) // respondida quando ainda arrendava
        let resultado = MotorDeDireitos.avaliar(p, respostas: r, hoje: A.data(2026, 10, 25), calendario: A.calendario)
        let visiveis = (resultado.temDireito + resultado.quase + resultado.talvez + resultado.futuro).map(\.id)
        #expect(!visiveis.contains("imtJovem"), "\(visiveis)")
        #expect(!visiveis.contains("garantiaPublica"), "\(visiveis)")

        var semResposta = r
        semResposta["primeiraHabitacao"] = nil
        let talvez = MotorDeDireitos.avaliar(p, respostas: semResposta, hoje: A.data(2026, 10, 25), calendario: A.calendario).talvez.map(\.id)
        #expect(!talvez.contains("imtJovem"))
    }

    @Test("Os estágios do IEFP duram 6 meses: a estimativa anual não conta 12")
    func estagioContaSeisMeses() throws {
        let p = try pacote
        let estagio = try #require(p.direitos.first { $0.id == "estagiosIEFP" })
        let estimativa = try #require(estagio.estimativa)
        #expect(estimativa.maximoAnual == Decimal(string: "8379.24"))
    }

    @Test("Porta 65 Jovem: quem não vive em Portugal não fica a «um passo»")
    func porta65QuaseExigeResidencia() throws {
        var r = Respostas()
        r["dataDeNascimento"] = .data(A.data(1999, 5, 10))
        r["residenteEmPortugal"] = .booleano(false)
        r["habitacao"] = .texto("arrendada")
        r["contratoRegistado"] = .booleano(false)
        let resultado = MotorDeDireitos.avaliar(try pacote, respostas: r, hoje: A.data(2026, 10, 25), calendario: A.calendario)
        #expect(!resultado.quase.map(\.id).contains("porta65Jovem"))
    }

    @Test("O apoio ao regresso do IEFP é só para o continente")
    func regressarSoNoContinente() throws {
        var r = Respostas()
        r["regressouDoEstrangeiro"] = .booleano(true)
        r["situacao"] = .texto("contaDeOutrem")
        r["residenteEmPortugal"] = .booleano(true)
        r["distrito"] = .texto("madeira")
        let resultado = MotorDeDireitos.avaliar(try pacote, respostas: r, hoje: A.data(2026, 10, 25), calendario: A.calendario)
        #expect(!resultado.temDireito.map(\.id).contains("regressarIEFP"))
        r["distrito"] = .texto("porto")
        let noPorto = MotorDeDireitos.avaliar(try pacote, respostas: r, hoje: A.data(2026, 10, 25), calendario: A.calendario)
        #expect(noPorto.temDireito.map(\.id).contains("regressarIEFP"))
    }

    @Test("Cada pergunta do questionário é usada por alguma regra — não se pergunta à toa")
    func todasAsPerguntasSaoUsadas() throws {
        let p = try pacote
        var condicoes: [Condicao] = p.direitos.flatMap { [$0.condicao] + $0.quase.map(\.condicao) + [$0.futuro].compactMap { $0 } }
        condicoes += p.verificacoes.compactMap(\.mostrarSe) + p.prazos.compactMap(\.mostrarSe) + p.perguntas.compactMap(\.mostrarSe)
        var usados = condicoes.reduce(into: Set<String>()) { $0.formUnion($1.campos) }
        // A idade calcula-se a partir da data de nascimento.
        if usados.contains("idade") { usados.insert("dataDeNascimento") }
        let porUsar = p.perguntas.map(\.id).filter { !usados.contains($0) }
        #expect(porUsar.isEmpty, "Perguntas que nenhuma regra usa: \(porUsar)")
    }
}

/// A versão inglesa do pacote só traduz texto: tudo o resto tem de ser igual,
/// senão o Descobrir daria resultados diferentes conforme a língua.
@Suite("Pacote PT em inglês")
struct PacotePTEmInglesTests {
    private func pares() throws -> (pt: PacoteDePais, en: PacoteDePais) {
        (try CarregadorDePacote.portugal.get(), try CarregadorDePacote.portugalEmIngles.get())
    }

    @Test("Mesmos ids, estados, parâmetros e fontes que o pacote em português")
    func mesmaEstrutura() throws {
        let (pt, en) = try pares()
        #expect(en.parametros == pt.parametros)
        #expect(en.perguntas.map(\.id) == pt.perguntas.map(\.id))
        #expect(en.perguntas.map { $0.opcoes.map(\.id) } == pt.perguntas.map { $0.opcoes.map(\.id) })
        #expect(en.direitos.map(\.id) == pt.direitos.map(\.id))
        #expect(en.direitos.map(\.estado) == pt.direitos.map(\.estado))
        #expect(en.direitos.map { $0.fontes.map(\.url) } == pt.direitos.map { $0.fontes.map(\.url) })
        #expect(en.verificacoes.map(\.id) == pt.verificacoes.map(\.id))
        #expect(en.prazos.map(\.id) == pt.prazos.map(\.id))
        #expect(en.guias.map(\.id) == pt.guias.map(\.id))
        #expect(en.guias.map { $0.checklist.count } == pt.guias.map { $0.checklist.count })
    }

    @Test("Os textos estão mesmo em inglês e nenhum ficou vazio")
    func textosTraduzidos() throws {
        let (pt, en) = try pares()
        for (p, e) in zip(pt.direitos, en.direitos) {
            #expect(!e.titulo.isEmpty && !e.resumo.isEmpty)
            #expect(e.titulo != p.titulo, "\(p.id) por traduzir")
        }
        for (p, e) in zip(pt.guias, en.guias) { #expect(e.titulo != p.titulo, "\(p.id) por traduzir") }
        for (p, e) in zip(pt.perguntas, en.perguntas) { #expect(!e.texto.isEmpty && !e.bloco.isEmpty, "\(p.id)") }
    }
}

import Foundation
import SwiftData

/// O que a Lumi faz com um pedido: percebe a intenção, calcula a resposta
/// com os dados reais (`AnaliseDaLumi`, `RepartidorDeExtra`) e, só quando a
/// pessoa confirma num cartão, muda os dados.
@MainActor
final class MotorDaLumi {
    private let contexto: ModelContext
    private let classificador: any ClassificadorDaLumi
    private let redator: (any RedatorDaLumi)?
    private let temPlus: () -> Bool
    private let hoje: () -> Date
    private let calendario: Calendar

    init(
        contexto: ModelContext,
        classificador: any ClassificadorDaLumi,
        redator: (any RedatorDaLumi)?,
        temPlus: @escaping () -> Bool,
        hoje: @escaping () -> Date = { .now },
        calendario: Calendar = .current
    ) {
        self.contexto = contexto
        self.classificador = classificador
        self.redator = redator
        self.temPlus = temPlus
        self.hoje = hoje
        self.calendario = calendario
    }

    /// As quatro sugestões do início da conversa.
    static var sugestoesIniciais: [String] {
        [
            String(localized: "Onde gasto mais?"),
            String(localized: "Onde posso poupar?"),
            String(localized: "Que subscrições não valem a pena?"),
            String(localized: "Organiza o meu mês"),
            String(localized: "Os meus documentos"),
        ]
    }

    // MARK: - Responder

    /// `soRegras`: as sugestões que a própria Lumi escreveu percebem-se pelas
    /// regras, na hora — sem esperar por um modelo.
    func responder(_ texto: String, soRegras: Bool = false, anteriores: [MensagemDaLumi] = []) async -> MensagemDaLumi {
        let nomes = recorrentes().filter { $0.ativa }.map(\.nome)
        let intencao = soRegras
            ? ClassificadorPorRegras.classificar(texto, subscricoes: nomes, hoje: hoje())
            : ((try? await classificador.classificar(texto, subscricoes: nomes, hoje: hoje()))
                ?? ClassificadorPorRegras.classificar(texto, subscricoes: nomes, hoje: hoje()))
        return await responder(a: intencao, anteriores: anteriores)
    }

    func responder(a intencao: IntencaoDaLumi, anteriores: [MensagemDaLumi] = []) async -> MensagemDaLumi {
        switch intencao {
        case .poupar, .subscricoes, .cancelar, .repartir, .organizarMes:
            guard temPlus() else { return convitePlus() }
        default:
            break
        }

        switch intencao {
        case .gastos(let periodo): return gastos(periodo)
        case .poupar: return poupar()
        case .subscricoes: return subscricoes()
        case .cancelar(let nome): return cancelar(nome)
        case .repartir(let valor): return repartir(valor)
        case .organizarMes:
            return lumi(
                String(localized: "Vamos organizar o mês. Respondes a umas perguntas rápidas e eu proponho a divisão — revês tudo antes de guardar."),
                cartoes: [.abrirQuestionario]
            )
        case .documentos(let pedido): return documentos(pedido)
        case .perguntaLivre(let pergunta): return await perguntaLivre(pergunta, anteriores: anteriores)
        case .ola:
            return lumi(
                String(localized: "Olá! Sou a Lumi. Posso ver onde gastas mais, onde podes poupar, que subscrições rever e repartir o dinheiro que entra a meio do mês."),
                sugestoes: Self.sugestoesIniciais
            )
        case .foraDoAmbito:
            return lumi(String(localized: "Só consigo ajudar com o teu dinheiro aqui na Lume. Experimenta uma destas:"), sugestoes: Self.sugestoesIniciais)
        }
    }

    private func lumi(_ texto: String, cartoes: [CartaoDaLumi] = [], sugestoes: [String] = []) -> MensagemDaLumi {
        MensagemDaLumi(autor: .lumi, texto: texto, cartoes: cartoes, sugestoes: sugestoes, data: hoje())
    }

    private func convitePlus() -> MensagemDaLumi {
        lumi(
            String(localized: "Isto faz parte do Lume Plus. Com o Plus, a Lumi procura onde poupar, revê as subscrições e reparte o dinheiro que entra."),
            cartoes: [.plus],
            sugestoes: [String(localized: "Onde gasto mais?")]
        )
    }

    // MARK: - Gastos

    private func gastos(_ periodo: PeriodoDaLumi) -> MensagemDaLumi {
        let (ano, mes) = periodo.anoMes(hoje: hoje(), calendario: calendario)
        let resumo = AnaliseDaLumi.gastos(fotografia(), ano: ano, mes: mes)
        let nomeDoMes = Self.nomeDoMes(ano: ano, mes: mes, calendario: calendario)
        let seguintes = [
            String(localized: "Onde posso poupar?"),
            periodo == .esteMes ? String(localized: "E no mês passado?") : String(localized: "Onde gasto mais?"),
            String(localized: "Que subscrições não valem a pena?"),
        ]
        guard resumo.total > .zero else {
            return lumi(String(localized: "Ainda não tens despesas registadas em \(nomeDoMes)."), sugestoes: seguintes)
        }

        var texto = periodo == .esteMes
            ? String(localized: "Este mês gastaste \(FormatadorDeMoeda.texto(resumo.total)).")
            : String(localized: "Em \(nomeDoMes) gastaste \(FormatadorDeMoeda.texto(resumo.total)).")
        let diferenca = resumo.total - resumo.totalAnterior
        if resumo.totalAnterior > .zero, diferenca != .zero {
            let valor = FormatadorDeMoeda.texto(abs(diferenca))
            texto += " " + (diferenca > .zero
                ? String(localized: "São mais \(valor) do que no mês anterior.")
                : String(localized: "São menos \(valor) do que no mês anterior."))
        }
        if let primeira = resumo.categorias.first {
            texto += " " + String(localized: "Onde vai mais: \(primeira.nome.traduzido), com \(FormatadorDeMoeda.texto(primeira.valor)).")
        }
        return lumi(texto, cartoes: [.gastos(resumo)], sugestoes: seguintes)
    }

    // MARK: - Documentos

    private func documentos(_ pedido: String) -> MensagemDaLumi {
        let guardados = ((try? contexto.fetch(FetchDescriptor<Documento>())) ?? []).map(\.ficha)
        guard !guardados.isEmpty else {
            return lumi(
                String(localized: "Ainda não tens documentos guardados. Digitaliza faturas, contratos e apólices no banco de documentos e eu encontro-os quando precisares."),
                cartoes: [.abrirDocumentos]
            )
        }
        var encontrados = PesquisaDeDocumentos.procurar(pedido, em: guardados, hoje: hoje(), calendario: calendario)
        // "Os meus documentos": sem nada para filtrar, os mais recentes.
        let geral = encontrados.isEmpty && PesquisaDeDocumentos.ePedidoGeral(pedido)
        if geral {
            encontrados = guardados.sorted { ($0.data ?? .distantPast) > ($1.data ?? .distantPast) }
        }
        guard !encontrados.isEmpty else {
            return lumi(
                String(localized: "Não encontrei esse documento. Experimenta dizer quem o emitiu ou de que mês é — ou procura no banco de documentos."),
                cartoes: [.abrirDocumentos]
            )
        }
        let mostrados = encontrados.prefix(5).map { ficha -> FichaDeDocumento in
            var leve = ficha
            leve.texto = ""
            return leve
        }
        let texto: String
        if geral {
            texto = String(localized: "Tens \(guardados.count) documentos guardados. Estes são os mais recentes:")
        } else if encontrados.count == 1 {
            texto = String(localized: "Encontrei-o:")
        } else {
            texto = String(localized: "Encontrei \(encontrados.count) documentos. Os que mais batem certo:")
        }
        return lumi(texto, cartoes: [.documentos(Array(mostrados))])
    }

    // MARK: - Uma frase rápida (quando se toca na Lumi)

    /// Um facto curto do mês, com os dados reais, para a Lumi dizer quando
    /// se toca nela. Nada se não houver despesas.
    func fraseRapida() -> String? {
        let ano = calendario.component(.year, from: hoje())
        let mes = calendario.component(.month, from: hoje())
        let resumo = AnaliseDaLumi.gastos(fotografia(), ano: ano, mes: mes)
        guard resumo.total > .zero else { return nil }
        let opcoes: [String?] = [
            resumo.categorias.first.map { String(localized: "Este mês, onde vai mais é \($0.nome.traduzido): \(FormatadorDeMoeda.texto($0.valor)).") },
            resumo.lojas.first.map { String(localized: "A loja onde mais gastaste este mês foi \($0.nome): \(FormatadorDeMoeda.texto($0.valor)).") },
            String(localized: "Até agora, este mês, gastaste \(FormatadorDeMoeda.texto(resumo.total))."),
        ]
        return opcoes.compactMap { $0 }.randomElement()
    }

    /// O mês num relance, para o cartão do histórico de conversas: o
    /// total gasto e onde vai mais. `nil` quando ainda não há gastos.
    struct Relance: Equatable {
        var mes: Int
        var total: Decimal
        var maiorCategoria: String?
        var valorDaMaior: Decimal?
        /// O maior sítio onde dá para poupar, em euros por ano.
        var poupancaPorAno: Decimal?
    }

    func relance() -> Relance? {
        let ano = calendario.component(.year, from: hoje())
        let mes = calendario.component(.month, from: hoje())
        let f = fotografia()
        let resumo = AnaliseDaLumi.gastos(f, ano: ano, mes: mes)
        guard resumo.total > .zero else { return nil }
        return Relance(
            mes: mes,
            total: resumo.total,
            maiorCategoria: resumo.categorias.first?.nome,
            valorDaMaior: resumo.categorias.first?.valor,
            poupancaPorAno: AnaliseDaLumi.poupancas(f).first?.porAno
        )
    }

    // MARK: - Poupar

    private func poupar() -> MensagemDaLumi {
        let sinais = Array(AnaliseDaLumi.poupancas(fotografia()).prefix(5))
        let seguintes = [String(localized: "Que subscrições não valem a pena?"), String(localized: "Onde gasto mais?")]
        guard !sinais.isEmpty else {
            // Sem movimentos não há nada para analisar — dizê-lo, em vez de dar os parabéns.
            let f = fotografia()
            let semMovimentos = AnaliseDaLumi.despesas(f, ano: calendario.component(.year, from: f.hoje), mes: calendario.component(.month, from: f.hoje)).isEmpty
            if semMovimentos {
                return lumi(
                    String(localized: "Ainda não tenho gastos teus deste mês para analisar. Regista o que gastas uns dias e eu mostro onde podes cortar. Se quiseres, diz-me quanto recebes e eu faço as contas contigo."),
                    sugestoes: [String(localized: "Organiza o meu mês")]
                )
            }
            return lumi(String(localized: "Não encontrei onde cortar este mês: os limites estão a ser cumpridos e não vejo subscrições a mais."), sugestoes: seguintes)
        }
        // Os sinais podem sobrepor-se (uma categoria acima do limite e as
        // compras pequenas dentro dela), por isso não se somam: diz-se o maior.
        let maior = sinais[0].porAno
        return lumi(
            String(localized: "Encontrei \(sinais.count) sítios onde podes poupar. O maior vale cerca de \(FormatadorDeMoeda.texto(maior)) por ano."),
            cartoes: [.poupancas(sinais)],
            sugestoes: seguintes
        )
    }

    // MARK: - Subscrições

    private func subscricoes() -> MensagemDaLumi {
        let veredictos = AnaliseDaLumi.subscricoes(fotografia())
        guard !veredictos.isEmpty else {
            return lumi(String(localized: "Ainda não tens subscrições registadas. Marca-as em Perfil → Contas fixas e eu passo a analisá-las."))
        }
        let total = veredictos.reduce(Decimal.zero) { $0 + $1.porAno }
        let aRever = veredictos.filter(\.rever).count
        var texto = String(localized: "Tens \(veredictos.count) subscrições, que custam \(FormatadorDeMoeda.texto(total)) por ano.")
        texto += " " + (aRever == 0
            ? String(localized: "Todas parecem em ordem.")
            : String(localized: "Vale a pena rever \(aRever)."))
        return lumi(
            texto,
            cartoes: veredictos.prefix(8).map { .subscricao($0, estado: .proposta) },
            sugestoes: [String(localized: "Onde posso poupar?"), String(localized: "Organiza o meu mês")]
        )
    }

    // MARK: - Cancelar

    private func cancelar(_ nome: String?) -> MensagemDaLumi {
        let ativas = recorrentes().filter(\.ativa)
        guard let nome, let recorrente = ativas.first(where: { $0.nome == nome }) else {
            let subscricoes = ativas.filter { $0.eSubscricao || $0.categoria?.nome == "Subscrições" }
            guard !subscricoes.isEmpty else {
                return lumi(String(localized: "Ainda não tens subscrições registadas. Marca-as em Perfil → Contas fixas e eu ajudo-te a cancelar."))
            }
            return lumi(
                String(localized: "Qual queres cancelar?"),
                sugestoes: subscricoes.prefix(4).map { String(localized: "Cancelar \($0.nome)") }
            )
        }
        return lumi(
            String(localized: "Não consigo cancelar a \(recorrente.nome) por ti, porque não tenho acesso à tua conta lá. Mas deixo tudo pronto: abre a página ou envia o pedido e depois carrega em «Já cancelei»."),
            cartoes: [cartaoDeCancelar(recorrente)]
        )
    }

    func cartaoDeCancelar(id: UUID) -> CartaoDaLumi? {
        recorrentes().first { $0.id == id }.map(cartaoDeCancelar)
    }

    private func cartaoDeCancelar(_ recorrente: Recorrente) -> CartaoDaLumi {
        let caminho = CancelamentoDeSubscricao.caminho(nome: recorrente.nome, hoje: hoje())
        return .cancelar(
            id: recorrente.id, nome: recorrente.nome, porAno: AnaliseDeRecorrentes.custoAnual(recorrente.valor),
            pagina: caminho.paginaDoServico, texto: caminho.textoDoPedido, estado: .proposta
        )
    }

    func marcarCancelada(id: UUID) {
        guard let recorrente = recorrentes().first(where: { $0.id == id }) else { return }
        recorrente.ativa = false
        try? contexto.save()
    }

    func manter(id: UUID) {
        guard let recorrente = recorrentes().first(where: { $0.id == id }) else { return }
        recorrente.ultimaPerguntaDeUso = hoje()
        try? contexto.save()
    }

    // MARK: - Repartir

    private func repartir(_ valor: Decimal?) -> MensagemDaLumi {
        guard let valor, valor > .zero else {
            return lumi(
                String(localized: "Quanto dinheiro entrou? Escreve, por exemplo, «recebi 10 €»."),
                sugestoes: [String(localized: "Recebi 10 €"), String(localized: "Recebi 50 €")]
            )
        }
        return lumi(
            String(localized: "Entraram \(FormatadorDeMoeda.texto(valor)). Proponho repartir assim, por cima do que já tinhas planeado. Nada muda até carregares em Aplicar."),
            cartoes: [.repartir(
                valor: valor, partes: proposta(para: valor),
                ano: calendario.component(.year, from: hoje()), mes: calendario.component(.month, from: hoje()),
                estado: .proposta
            )]
        )
    }

    func proposta(para valor: Decimal) -> [RepartidorDeExtra.Parte] {
        let agora = hoje()
        let gastoPorCategoria = Dictionary(
            grouping: transacoes().filter {
                $0.tipo == .despesa && calendario.isDate($0.data, equalTo: agora, toGranularity: .month)
            },
            by: { $0.categoria?.id }
        ).mapValues { $0.reduce(Decimal.zero) { $0 + $1.valor } }

        let categorias = categoriasGuardadas().map {
            RepartidorDeExtra.CategoriaDoMes(
                nome: $0.nome, base: $0.orcamentoMensal, limite: $0.limite(em: agora, calendario: calendario),
                gasto: gastoPorCategoria[$0.id] ?? .zero
            )
        }
        return RepartidorDeExtra.propor(valor: valor, categorias: categorias, metas: fotografia().metas, hoje: agora, calendario: calendario)
    }

    /// Reforça os limites só deste mês, junta às metas e soma ao rendimento
    /// do mês. A parte de folga fica disponível para gastar. Devolve falso,
    /// sem mudar nada, se a proposta é de outro mês ou se alguma categoria
    /// ou meta já não existe.
    @discardableResult
    func aplicarReparticao(valor: Decimal, partes: [RepartidorDeExtra.Parte], ano: Int, mes: Int) -> Bool {
        let agora = hoje()
        guard ano == calendario.component(.year, from: agora), mes == calendario.component(.month, from: agora) else { return false }
        let categorias = categoriasGuardadas()
        let metas = (try? contexto.fetch(FetchDescriptor<Meta>())) ?? []
        let tudoExiste = partes.allSatisfy { parte in
            switch parte.destino {
            case .categoria(let nome): categorias.contains { $0.nome == nome }
            case .meta(let id, _): metas.contains { $0.id == id }
            case .folga: true
            }
        }
        guard tudoExiste else { return false }
        let motivo = String(localized: "Dinheiro extra de \(FormatadorDeMoeda.texto(valor))")
        var paraMetas = Decimal.zero

        for parte in partes where parte.valor > .zero {
            switch parte.destino {
            case .categoria(let nome):
                guard let categoria = categorias.first(where: { $0.nome == nome }) else { continue }
                contexto.insert(ReforcoDoLimite(ano: ano, mes: mes, valor: parte.valor, motivo: motivo, criadoEm: agora, categoria: categoria))
            case .meta(let id, _):
                guard let meta = metas.first(where: { $0.id == id }) else { continue }
                meta.valorPoupado += parte.valor
                contexto.insert(ReforcoDaMeta(valor: parte.valor, data: agora, meta: meta))
                paraMetas += parte.valor
            case .folga:
                break
            }
        }

        // O rendimento só se mexe se o mês já tem um: sem ele, a Lume
        // continua a pedir o rendimento em vez de mostrar contas com 10 €.
        if let definicoes = ((try? contexto.fetch(FetchDescriptor<DefinicoesDoMes>())) ?? []).first(where: { $0.ano == ano && $0.mes == mes }),
           definicoes.rendimentoEsperado > .zero {
            definicoes.rendimentoEsperado += valor
            definicoes.poupancaPlaneada += paraMetas
        }
        try? contexto.save()
        return true
    }

    // MARK: - Perguntas livres

    private func perguntaLivre(_ pergunta: String, anteriores: [MensagemDaLumi] = []) async -> MensagemDaLumi {
        let factos = perfil() + "\n" + AnaliseDaLumi.factos(fotografia())
        if let redator, let resposta = try? await redator.responder(
            pergunta: PedidoDeResposta.pergunta(pergunta, anteriores: anteriores), factos: factos
        ) {
            return lumi(resposta, sugestoes: [String(localized: "Onde gasto mais?"), String(localized: "Onde posso poupar?")])
        }
        var resposta = gastos(.esteMes)
        resposta.texto = String(localized: "Para perguntas livres preciso do Apple Intelligence ou da chave do Claude. Entretanto, fica o resumo do mês:") + " " + resposta.texto
        return resposta
    }

    /// Quem é a pessoa, pelas respostas dos questionários e pelo mês:
    /// sem isto, "como estudante com 700 €" não tem contexto nenhum.
    func perfil() -> String {
        var linhas: [String] = ["Perfil:"]
        let agora = hoje()
        let ano = calendario.component(.year, from: agora)
        let mes = calendario.component(.month, from: agora)
        let definicoes = (try? contexto.fetch(FetchDescriptor<DefinicoesDoMes>())) ?? []
        if let doMes = definicoes.first(where: { $0.ano == ano && $0.mes == mes }), doMes.rendimentoEsperado > .zero {
            let rendimento = doMes.rendimentoEsperado
            linhas.append("- Rendimento esperado este mês: \(AnaliseDaLumi.euros(rendimento)) €.")
        } else {
            linhas.append("- Ainda não indicou o rendimento deste mês.")
        }

        let descobrir = PerfilFinanceiro.atual(em: contexto).respostas.comDerivados(hoje: agora, calendario: calendario)
        func texto(_ campo: String) -> String? {
            if case .texto(let valor) = descobrir[campo] { return valor }
            return nil
        }
        if case .numero(let idade) = descobrir["idade"] { linhas.append("- Idade: \(idade) anos.") }
        let situacoes = ["estudante": "estudante", "contaDeOutrem": "trabalha por conta de outrem",
                         "contaPropria": "trabalha por conta própria", "desempregado": "desempregado/a",
                         "reformado": "reformado/a", "outro": "outra situação"]
        var escolhidas: [String] = []
        switch descobrir["situacao"] {
        case .texto(let id): escolhidas = [id]
        case .opcoes(let ids): escolhidas = ids
        default: break
        }
        let situacao = escolhidas.compactMap { situacoes[$0] }.joined(separator: " e ")
        if !situacao.isEmpty { linhas.append("- Situação: \(situacao).") }
        let contratos = ["semTermo": "contrato sem termo", "aTermo": "contrato a prazo", "temporario": "trabalho temporário",
                         "estagio": "estágio", "semContrato": "sem contrato, não declarado"]
        if let c = texto("tipoDeContrato").flatMap({ contratos[$0] }) { linhas.append("- Trabalho: \(c).") }
        let descontos = ["nunca": "nunca trabalhou nem descontou", "antes": "já descontou, agora não", "agora": "desconta agora"]
        if let d = texto("descontos").flatMap({ descontos[$0] }) { linhas.append("- Descontos: \(d).") }
        let irs = ["proprio": "entrega o próprio IRS", "dependente": "é dependente no IRS dos pais", "nenhum": "não entrega IRS"]
        if let i = texto("irs").flatMap({ irs[$0] }) { linhas.append("- IRS: \(i).") }
        let quem = ["eu": "paga as próprias despesas", "partilhado": "paga parte das despesas, a família o resto", "familia": "os pais ou a família pagam as despesas"]
        if let q = texto("quemPaga").flatMap({ quem[$0] }) { linhas.append("- Despesas: \(q).") }
        let casas = ["pais": "vive em casa dos pais ou da família", "arrendada": "vive numa casa arrendada",
                     "propria": "vive em casa própria já paga", "creditoHabitacao": "vive em casa própria com crédito"]
        if let c = texto("habitacao").flatMap({ casas[$0] }) { linhas.append("- Casa: \(c).") }

        if let divisao = RespostasDaDivisao.guardadas(), divisao.perfilRespondidoEm != nil {
            linhas.append("- Vive: \(divisao.agregado.tituloNoPedido.lowercased()); \(divisao.contasDaCasa.tituloNoPedido).")
            var transporte = "- Transporte: \(divisao.transporte.tituloNoPedido)"
            if divisao.transporte == .carro || divisao.transporte == .ambos { transporte += ", carro \(divisao.carro.tituloNoPedido)" }
            if divisao.gastoComTransporte > .zero { transporte += ", cerca de \(AnaliseDaLumi.euros(divisao.gastoComTransporte)) €/mês" }
            linhas.append(transporte + ".")
            linhas.append("- Objetivo principal: \(divisao.objetivo.tituloNoPedido.lowercased()).")
            linhas.append(divisao.percentagemDePoupanca.map { "- Quer poupar \($0)% do que recebe." } ?? "- Quer poupar o que sobrar.")
        }
        return linhas.count > 1 ? linhas.joined(separator: "\n") : "Perfil: a pessoa ainda não respondeu aos questionários."
    }

    // MARK: - Dados

    private func recorrentes() -> [Recorrente] { (try? contexto.fetch(FetchDescriptor<Recorrente>())) ?? [] }
    private func transacoes() -> [Transacao] { (try? contexto.fetch(FetchDescriptor<Transacao>())) ?? [] }
    private func categoriasGuardadas() -> [Categoria] {
        (try? contexto.fetch(FetchDescriptor<Categoria>(sortBy: [SortDescriptor(\.ordem)]))) ?? []
    }

    func fotografia() -> AnaliseDaLumi.Fotografia {
        let agora = hoje()
        return AnaliseDaLumi.Fotografia(
            movimentos: transacoes().map {
                .init(valor: $0.valor, tipo: $0.tipo, data: $0.data, categoria: $0.categoria?.nome, loja: $0.loja, descricao: $0.descricao)
            },
            categorias: categoriasGuardadas().map { .init(nome: $0.nome, limite: $0.limite(em: agora, calendario: calendario)) },
            recorrentes: recorrentes().map { r in
                .init(
                    // Também conta como subscrição o que está na categoria Subscrições,
                    // mesmo que não se tenha marcado à mão.
                    id: r.id, nome: r.nome, valor: r.valor, ativa: r.ativa,
                    eSubscricao: r.eSubscricao || r.categoria?.nome == "Subscrições",
                    fimDaFidelizacao: r.fimDaFidelizacao, ultimaPerguntaDeUso: r.ultimaPerguntaDeUso,
                    pagamentos: (r.pagamentos ?? []).sorted { $0.data < $1.data }.map(\.valor)
                )
            },
            metas: ((try? contexto.fetch(FetchDescriptor<Meta>())) ?? []).map {
                .init(id: $0.id, nome: $0.nome, alvo: $0.valorAlvo, poupado: $0.valorPoupado, prazo: $0.dataLimite)
            },
            hoje: agora,
            calendario: calendario
        )
    }

    static func nomeDoMes(ano: Int, mes: Int, calendario: Calendar = .current) -> String {
        guard let data = calendario.date(from: DateComponents(year: ano, month: mes, day: 1)) else { return "" }
        let formato = data.formatted(.dateTime.month(.wide))
        return ano == calendario.component(.year, from: .now) ? formato : "\(formato) \(ano)"
    }
}

/// As conversas ficam só neste iPhone: um ficheiro JSON fora do iCloud e
/// fora da cópia de segurança, com as últimas 200 mensagens de cada uma.
nonisolated struct HistoricoDaLumi: Sendable {
    let pasta: URL

    init(pasta: URL = URL.applicationSupportDirectory.appending(path: "Lumi")) {
        self.pasta = pasta
    }

    private var ficheiro: URL { pasta.appending(path: "conversas.json") }
    /// A conversa única de antes do histórico; lida uma vez e apagada.
    private var ficheiroAntigo: URL { pasta.appending(path: "conversa.json") }

    func carregar() -> ArquivoDeConversas {
        if let dados = try? Data(contentsOf: ficheiro),
           let arquivo = try? JSONDecoder().decode(ArquivoDeConversas.self, from: dados) {
            return arquivo
        }
        if let dados = try? Data(contentsOf: ficheiroAntigo),
           let antigas = try? JSONDecoder().decode([MensagemDaLumi].self, from: dados) {
            return ArquivoDeConversas(migrando: antigas)
        }
        return ArquivoDeConversas()
    }

    func guardar(_ arquivo: ArquivoDeConversas) {
        guard let dados = try? JSONEncoder().encode(arquivo) else { return }
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        var url = ficheiro
        try? dados.write(to: url, options: [.atomic, .completeFileProtection])
        var valores = URLResourceValues()
        valores.isExcludedFromBackup = true
        try? url.setResourceValues(valores)
        try? FileManager.default.removeItem(at: ficheiroAntigo)
    }

    func apagar() {
        try? FileManager.default.removeItem(at: ficheiro)
        try? FileManager.default.removeItem(at: ficheiroAntigo)
    }
}

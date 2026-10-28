import Foundation
import SwiftData

/// Ponte entre o ficheiro `.lume` (JSON, `CopiaDeSeguranca`) e os modelos do
/// SwiftData. Importar substitui tudo — mais simples e mais seguro do que
/// tentar juntar dados antigos com novos sem arriscar duplicados.
@MainActor
enum GestorDeCopiaDeSeguranca {
    enum Erro: Swift.Error {
        case versaoFutura
    }

    // MARK: - Exportar

    static func exportar(de contexto: ModelContext) throws -> Data {
        var copia = CopiaDeSeguranca()

        copia.categorias = try contexto.fetch(FetchDescriptor<Categoria>()).map {
            CategoriaDTO(id: $0.id, nome: $0.nome, simbolo: $0.simbolo, corHex: $0.corHex, orcamentoMensal: $0.orcamentoMensal, ordem: $0.ordem, deducaoRaw: $0.deducaoRaw)
        }
        copia.contas = try contexto.fetch(FetchDescriptor<Conta>()).map {
            ContaDTO(id: $0.id, nome: $0.nome, tipoRaw: $0.tipoRaw, saldoInicial: $0.saldoInicial, principal: $0.principal, desenho: $0.desenhoRaw)
        }
        copia.transacoes = try contexto.fetch(FetchDescriptor<Transacao>()).map {
            TransacaoDTO(
                id: $0.id, valor: $0.valor, tipoRaw: $0.tipoRaw, descricao: $0.descricao, loja: $0.loja,
                data: $0.data, nota: $0.nota, fotoDoTalao: $0.fotoDoTalao, criadaEm: $0.criadaEm, origemRaw: $0.origemRaw,
                categoriaId: $0.categoria?.id, contaId: $0.conta?.id, recorrenteId: $0.recorrente?.id
            )
        }
        copia.metas = try contexto.fetch(FetchDescriptor<Meta>()).map {
            MetaDTO(id: $0.id, nome: $0.nome, descricao: $0.descricao, valorAlvo: $0.valorAlvo, valorPoupado: $0.valorPoupado, dataLimite: $0.dataLimite, simbolo: $0.simbolo)
        }
        copia.reforcosDeMeta = try contexto.fetch(FetchDescriptor<ReforcoDaMeta>()).map {
            ReforcoDaMetaDTO(id: $0.id, valor: $0.valor, data: $0.data, metaId: $0.meta?.id)
        }
        copia.reforcosDoLimite = try contexto.fetch(FetchDescriptor<ReforcoDoLimite>()).map {
            ReforcoDoLimiteDTO(id: $0.id, ano: $0.ano, mes: $0.mes, valor: $0.valor, motivo: $0.motivo, criadoEm: $0.criadoEm, categoriaId: $0.categoria?.id)
        }
        copia.documentos = try contexto.fetch(FetchDescriptor<Documento>()).map {
            DocumentoDTO(
                id: $0.id, titulo: $0.titulo, tipoRaw: $0.tipoRaw, entidade: $0.entidade, data: $0.data, valor: $0.valor,
                texto: $0.texto, nota: $0.nota, paginas: $0.paginas, pdf: $0.pdf, miniatura: $0.miniatura, criadoEm: $0.criadoEm,
                pastaID: $0.pastaID
            )
        }
        copia.pastasDeDocumentos = try contexto.fetch(FetchDescriptor<PastaDeDocumentos>()).map {
            PastaDeDocumentosDTO(id: $0.id, nome: $0.nome, criadaEm: $0.criadaEm)
        }
        copia.recorrentes = try contexto.fetch(FetchDescriptor<Recorrente>()).map {
            RecorrenteDTO(
                id: $0.id, nome: $0.nome, valor: $0.valor, diaDoMes: $0.diaDoMes, ativa: $0.ativa,
                ultimoPagamentoEm: $0.ultimoPagamentoEm, eSubscricao: $0.eSubscricao,
                fimDaFidelizacao: $0.fimDaFidelizacao, ultimaPerguntaDeUso: $0.ultimaPerguntaDeUso,
                categoriaId: $0.categoria?.id
            )
        }
        copia.definicoesDoMes = try contexto.fetch(FetchDescriptor<DefinicoesDoMes>()).map {
            DefinicoesDoMesDTO(id: $0.id, ano: $0.ano, mes: $0.mes, rendimentoEsperado: $0.rendimentoEsperado, poupancaPlaneada: $0.poupancaPlaneada)
        }
        copia.consultasDeCompra = try contexto.fetch(FetchDescriptor<ConsultaDeCompra>()).map {
            ConsultaDeCompraDTO(
                id: $0.id, produto: $0.produto, precoConsultado: $0.precoConsultado, precoNormal: $0.precoNormal,
                precoMaisBarato: $0.precoMaisBarato, lojaMaisBarata: $0.lojaMaisBarata, veredicto: $0.veredicto,
                nivelRaw: $0.nivelRaw, problemas: $0.problemas, alternativaNome: $0.alternativaNome,
                alternativaPreco: $0.alternativaPreco, fontes: $0.fontes, consultadaEm: $0.consultadaEm,
                decisaoRaw: $0.decisaoRaw, aVigiar: $0.aVigiar, precoAlvo: $0.precoAlvo
            )
        }
        copia.cartoesDaCarteira = try contexto.fetch(FetchDescriptor<CartaoDaCarteira>()).map {
            CartaoDaCarteiraDTO(id: $0.id, nomeDoCartao: $0.nomeDoCartao, contaId: $0.conta?.id)
        }
        copia.sugestoesIgnoradas = try contexto.fetch(FetchDescriptor<SugestaoDeRecorrenteIgnorada>()).map {
            SugestaoDeRecorrenteIgnoradaDTO(id: $0.id, nome: $0.nome)
        }
        copia.garantias = try contexto.fetch(FetchDescriptor<Garantia>()).map {
            GarantiaDTO(
                id: $0.id, produto: $0.produto, loja: $0.loja, dataDaCompra: $0.dataDaCompra, valor: $0.valor,
                duracaoEmMeses: $0.duracaoEmMeses, prazoDeDevolucao: $0.prazoDeDevolucao, fotoDoTalao: $0.fotoDoTalao, criadaEm: $0.criadaEm
            )
        }

        copia.perfis = try contexto.fetch(FetchDescriptor<PerfilFinanceiro>()).map {
            PerfilFinanceiroDTO(id: $0.id, respostasJSON: $0.respostasJSON, atualizadoEm: $0.atualizadoEm, direitosVistos: $0.direitosVistos)
        }
        copia.verificacoes = try contexto.fetch(FetchDescriptor<EstadoDeVerificacao>()).map {
            EstadoDeVerificacaoDTO(idDaVerificacao: $0.idDaVerificacao, estadoRaw: $0.estadoRaw, atualizadoEm: $0.atualizadoEm)
        }
        copia.dividas = try contexto.fetch(FetchDescriptor<Divida>()).map {
            DividaDTO(
                id: $0.id, nome: $0.nome, tipoRaw: $0.tipoRaw, saldo: $0.saldo, taxaAnual: $0.taxaAnual, prestacao: $0.prestacao,
                diaDoMes: $0.diaDoMes, precoOriginal: $0.precoOriginal, prestacoesEmFalta: $0.prestacoesEmFalta, criadaEm: $0.criadaEm
            )
        }

        let codificador = JSONEncoder()
        codificador.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try codificador.encode(copia)
    }

    // MARK: - Importar

    /// Substitui todos os dados atuais pelos do ficheiro. Não há volta a dar.
    static func importar(_ dados: Data, para contexto: ModelContext) throws {
        let copia = try JSONDecoder().decode(CopiaDeSeguranca.self, from: dados)
        guard copia.versao <= CopiaDeSeguranca.versaoAtual else { throw Erro.versaoFutura }

        apagarTudo(em: contexto)

        var categorias: [UUID: Categoria] = [:]
        for dto in copia.categorias {
            let categoria = Categoria(nome: dto.nome, simbolo: dto.simbolo, corHex: dto.corHex, orcamentoMensal: dto.orcamentoMensal, ordem: dto.ordem)
            categoria.id = dto.id
            categoria.deducaoRaw = dto.deducaoRaw
            contexto.insert(categoria)
            categorias[dto.id] = categoria
        }

        var contas: [UUID: Conta] = [:]
        for dto in copia.contas {
            let conta = Conta(nome: dto.nome, tipo: TipoConta(rawValue: dto.tipoRaw) ?? .aOrdem, saldoInicial: dto.saldoInicial, principal: dto.principal)
            conta.desenhoRaw = dto.desenho ?? ""
            conta.id = dto.id
            contexto.insert(conta)
            contas[dto.id] = conta
        }

        var recorrentes: [UUID: Recorrente] = [:]
        for dto in copia.recorrentes {
            let recorrente = Recorrente(
                nome: dto.nome, valor: dto.valor, diaDoMes: dto.diaDoMes,
                categoria: dto.categoriaId.flatMap { categorias[$0] }, ativa: dto.ativa,
                ultimoPagamentoEm: dto.ultimoPagamentoEm, eSubscricao: dto.eSubscricao,
                fimDaFidelizacao: dto.fimDaFidelizacao, ultimaPerguntaDeUso: dto.ultimaPerguntaDeUso
            )
            recorrente.id = dto.id
            contexto.insert(recorrente)
            recorrentes[dto.id] = recorrente
        }

        for dto in copia.transacoes {
            let transacao = Transacao(
                valor: dto.valor, tipo: TipoTransacao(rawValue: dto.tipoRaw) ?? .despesa, descricao: dto.descricao,
                loja: dto.loja, data: dto.data, nota: dto.nota,
                categoria: dto.categoriaId.flatMap { categorias[$0] }, conta: dto.contaId.flatMap { contas[$0] },
                recorrente: dto.recorrenteId.flatMap { recorrentes[$0] }, origem: OrigemTransacao(rawValue: dto.origemRaw) ?? .manual
            )
            transacao.id = dto.id
            transacao.fotoDoTalao = dto.fotoDoTalao
            transacao.criadaEm = dto.criadaEm
            contexto.insert(transacao)
        }

        var metas: [UUID: Meta] = [:]
        for dto in copia.metas {
            let meta = Meta(nome: dto.nome, descricao: dto.descricao, valorAlvo: dto.valorAlvo, valorPoupado: dto.valorPoupado, dataLimite: dto.dataLimite, simbolo: dto.simbolo)
            meta.id = dto.id
            contexto.insert(meta)
            metas[dto.id] = meta
        }

        for dto in copia.reforcosDeMeta {
            let reforco = ReforcoDaMeta(valor: dto.valor, data: dto.data, meta: dto.metaId.flatMap { metas[$0] })
            reforco.id = dto.id
            contexto.insert(reforco)
        }

        for dto in copia.reforcosDoLimite ?? [] {
            let reforco = ReforcoDoLimite(
                ano: dto.ano, mes: dto.mes, valor: dto.valor, motivo: dto.motivo, criadoEm: dto.criadoEm,
                categoria: dto.categoriaId.flatMap { categorias[$0] }
            )
            reforco.id = dto.id
            contexto.insert(reforco)
        }

        for dto in copia.documentos ?? [] {
            let documento = Documento(
                titulo: dto.titulo, tipo: TipoDeDocumento(rawValue: dto.tipoRaw) ?? .outro, entidade: dto.entidade,
                data: dto.data, valor: dto.valor, texto: dto.texto, paginas: dto.paginas, pdf: dto.pdf, miniatura: dto.miniatura
            )
            documento.id = dto.id
            documento.nota = dto.nota
            documento.criadoEm = dto.criadoEm
            documento.pastaID = dto.pastaID
            contexto.insert(documento)
        }

        for dto in copia.pastasDeDocumentos ?? [] {
            let pasta = PastaDeDocumentos(nome: dto.nome)
            pasta.id = dto.id
            pasta.criadaEm = dto.criadaEm
            contexto.insert(pasta)
        }

        for dto in copia.definicoesDoMes {
            let definicoes = DefinicoesDoMes(ano: dto.ano, mes: dto.mes, rendimentoEsperado: dto.rendimentoEsperado, poupancaPlaneada: dto.poupancaPlaneada)
            definicoes.id = dto.id
            contexto.insert(definicoes)
        }

        for dto in copia.consultasDeCompra {
            let consulta = ConsultaDeCompra(
                produto: dto.produto, precoConsultado: dto.precoConsultado, precoNormal: dto.precoNormal,
                precoMaisBarato: dto.precoMaisBarato, lojaMaisBarata: dto.lojaMaisBarata, veredicto: dto.veredicto,
                nivel: NivelDePreco(rawValue: dto.nivelRaw) ?? .razoavel, problemas: dto.problemas,
                alternativaNome: dto.alternativaNome, alternativaPreco: dto.alternativaPreco, fontes: dto.fontes, consultadaEm: dto.consultadaEm
            )
            consulta.id = dto.id
            consulta.decisaoRaw = dto.decisaoRaw
            consulta.aVigiar = dto.aVigiar
            consulta.precoAlvo = dto.precoAlvo
            contexto.insert(consulta)
        }

        for dto in copia.cartoesDaCarteira {
            let cartao = CartaoDaCarteira(nomeDoCartao: dto.nomeDoCartao, conta: dto.contaId.flatMap { contas[$0] })
            cartao.id = dto.id
            contexto.insert(cartao)
        }

        for dto in copia.sugestoesIgnoradas {
            let sugestao = SugestaoDeRecorrenteIgnorada(nome: dto.nome)
            sugestao.id = dto.id
            contexto.insert(sugestao)
        }

        for dto in copia.garantias {
            let garantia = Garantia(
                produto: dto.produto, loja: dto.loja, dataDaCompra: dto.dataDaCompra, valor: dto.valor,
                duracaoEmMeses: dto.duracaoEmMeses, prazoDeDevolucao: dto.prazoDeDevolucao, fotoDoTalao: dto.fotoDoTalao
            )
            garantia.id = dto.id
            garantia.criadaEm = dto.criadaEm
            contexto.insert(garantia)
        }

        for dto in copia.perfis ?? [] {
            let perfil = PerfilFinanceiro()
            perfil.id = dto.id
            perfil.respostasJSON = dto.respostasJSON
            perfil.direitosVistos = dto.direitosVistos
            perfil.atualizadoEm = dto.atualizadoEm
            contexto.insert(perfil)
        }

        for dto in copia.verificacoes ?? [] {
            let estado = EstadoDeVerificacao(idDaVerificacao: dto.idDaVerificacao, estado: EstadoDaVerificacao(rawValue: dto.estadoRaw) ?? .porVer)
            estado.atualizadoEm = dto.atualizadoEm
            contexto.insert(estado)
        }

        for dto in copia.dividas ?? [] {
            let divida = Divida(
                nome: dto.nome, tipo: TipoDeDivida(rawValue: dto.tipoRaw) ?? .outro, saldo: dto.saldo, taxaAnual: dto.taxaAnual,
                prestacao: dto.prestacao, diaDoMes: dto.diaDoMes, precoOriginal: dto.precoOriginal, prestacoesEmFalta: dto.prestacoesEmFalta
            )
            divida.id = dto.id
            divida.criadaEm = dto.criadaEm
            contexto.insert(divida)
        }

        try contexto.save()
    }

    private static func apagarTudo(em contexto: ModelContext) {
        try? contexto.delete(model: Transacao.self)
        try? contexto.delete(model: Documento.self)
        try? contexto.delete(model: PastaDeDocumentos.self)
        try? contexto.delete(model: ReforcoDaMeta.self)
        try? contexto.delete(model: ReforcoDoLimite.self)
        try? contexto.delete(model: Meta.self)
        try? contexto.delete(model: Recorrente.self)
        try? contexto.delete(model: Categoria.self)
        try? contexto.delete(model: Conta.self)
        try? contexto.delete(model: DefinicoesDoMes.self)
        try? contexto.delete(model: ConsultaDeCompra.self)
        try? contexto.delete(model: CartaoDaCarteira.self)
        try? contexto.delete(model: SugestaoDeRecorrenteIgnorada.self)
        try? contexto.delete(model: Garantia.self)
        try? contexto.delete(model: PerfilFinanceiro.self)
        try? contexto.delete(model: EstadoDeVerificacao.self)
        try? contexto.delete(model: Divida.self)
    }
}

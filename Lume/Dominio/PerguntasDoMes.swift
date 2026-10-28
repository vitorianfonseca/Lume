import Foundation

/// A parte "Este mês" do questionário da divisão: as perguntas mudam com o
/// que aconteceu no mês passado, com o que cai este mês e com a época do ano.
/// São escolhidas por regras (sem modelo), para funcionarem sempre.
nonisolated struct PerguntaDoMes: Identifiable, Equatable, Sendable {
    struct Opcao: Equatable, Sendable {
        var id: String
        var titulo: String
        /// Em português, para o pedido ao modelo (não se traduz).
        var tituloNoPedido: String
    }

    enum Tipo: Equatable, Sendable {
        case escolha([Opcao])
        case valor
        case texto
    }

    var id: String
    var texto: String
    var porque: String
    var tipo: Tipo
    /// A situação, em português, para o pedido ao modelo.
    var noPedido: String

    /// A resposta guardada, em português, para o pedido ao modelo.
    func respostaNoPedido(_ resposta: String) -> String? {
        let limpa = resposta.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpa.isEmpty else { return nil }
        switch tipo {
        case .escolha(let opcoes): return opcoes.first { $0.id == limpa }?.tituloNoPedido
        case .valor: return limpa == "0" ? nil : "\(limpa) €"
        case .texto: return limpa
        }
    }
}

nonisolated enum PerguntasDoMes {
    struct CategoriaNoMesAnterior: Sendable {
        var nome: String
        var limite: Decimal
        var gasto: Decimal
    }

    struct MetaComPrazo: Sendable {
        var nome: String
        var porMes: Decimal
    }

    struct Rendimento: Sendable {
        var variavel: Bool
        /// O rendimento do mês passado, se houver.
        var habitual: Decimal?
        /// O que se está a dividir agora.
        var recebido: Decimal
    }

    struct Contexto: Sendable {
        var hoje: Date
        var categoriasMesAnterior: [CategoriaNoMesAnterior]
        var fidelizacoesAAcabar: [String]
        var metasComPrazo: [MetaComPrazo]
        var rendimento: Rendimento
    }

    static func gerar(_ c: Contexto, calendario: Calendar = .current) -> [PerguntaDoMes] {
        var perguntas: [PerguntaDoMes] = []
        let mes = calendario.component(.month, from: c.hoje)

        // O mês passado: onde se passou do limite e onde sobrou.
        let passaram = c.categoriasMesAnterior
            .filter { $0.limite > .zero && $0.gasto > $0.limite }
            .sorted { ($0.gasto - $0.limite) > ($1.gasto - $1.limite) }
            .prefix(3)
        for categoria in passaram {
            let excesso = FormatadorDeMoeda.texto(categoria.gasto - categoria.limite)
            perguntas.append(PerguntaDoMes(
                id: "limite:\(categoria.nome)",
                texto: String(localized: "No mês passado, \(categoria.nome.traduzido) passou o limite em \(excesso). E este mês?"),
                porque: String(localized: "Um limite que se passa sempre é um limite irrealista."),
                tipo: .escolha([
                    .init(id: "aumentar", titulo: String(localized: "Aumentar o limite"), tituloNoPedido: "Aumentar o limite"),
                    .init(id: "apertar", titulo: String(localized: "Manter e apertar"), tituloNoPedido: "Manter e apertar"),
                    .init(id: "igual", titulo: String(localized: "Deixar como está"), tituloNoPedido: "Deixar como está"),
                ]),
                noPedido: "No mês passado, \(categoria.nome) passou o limite em \(PedidoDeDivisao.euros(categoria.gasto - categoria.limite)) €"
            ))
        }

        let sobraram = c.categoriasMesAnterior
            .filter { $0.limite > .zero && $0.limite - $0.gasto >= 20 && $0.gasto <= $0.limite * Decimal(string: "0.75")! }
            .sorted { ($0.limite - $0.gasto) > ($1.limite - $1.gasto) }
            .prefix(2)
        for categoria in sobraram {
            let sobra = FormatadorDeMoeda.texto(categoria.limite - categoria.gasto)
            perguntas.append(PerguntaDoMes(
                id: "sobrou:\(categoria.nome)",
                texto: String(localized: "Sobraram \(sobra) em \(categoria.nome.traduzido) no mês passado. Baixo o limite?"),
                porque: String(localized: "O que não usas pode ir para a poupança ou para onde falta."),
                tipo: .escolha([
                    .init(id: "baixar", titulo: String(localized: "Sim, baixar"), tituloNoPedido: "Baixar o limite"),
                    .init(id: "igual", titulo: String(localized: "Deixar como está"), tituloNoPedido: "Deixar como está"),
                ]),
                noPedido: "No mês passado sobraram \(PedidoDeDivisao.euros(categoria.limite - categoria.gasto)) € em \(categoria.nome)"
            ))
        }

        // O que cai este mês.
        for nome in c.fidelizacoesAAcabar.prefix(2) {
            perguntas.append(PerguntaDoMes(
                id: "fidelizacao:\(nome)",
                texto: String(localized: "A fidelização da \(nome) acaba este mês. O que vais fazer?"),
                porque: String(localized: "É a melhor altura para mudar ou pedir um preço melhor."),
                tipo: .escolha([
                    .init(id: "mudar", titulo: String(localized: "Mudar ou cancelar"), tituloNoPedido: "Vai mudar ou cancelar"),
                    .init(id: "renegociar", titulo: String(localized: "Pedir um preço melhor"), tituloNoPedido: "Vai renegociar"),
                    .init(id: "manter", titulo: String(localized: "Manter"), tituloNoPedido: "Mantém"),
                ]),
                noPedido: "A fidelização de \(nome) acaba este mês"
            ))
        }

        // A época do ano.
        switch mes {
        case 9:
            perguntas.append(reserva(
                id: "aulas", texto: String(localized: "Setembro é regresso às aulas. Quanto queres pôr de parte para isso?"),
                porque: String(localized: "Livros, material e roupa chegam todos ao mesmo tempo."),
                noPedido: "Regresso às aulas: quer pôr de parte"
            ))
        case 12:
            perguntas.append(reserva(
                id: "natal", texto: String(localized: "Quanto queres gastar no Natal este ano?"),
                porque: String(localized: "Com um valor decidido, as prendas não comem o mês todo."),
                noPedido: "Natal: quer pôr de parte"
            ))
        case 6, 7, 8:
            perguntas.append(reserva(
                id: "ferias", texto: String(localized: "Vais de férias? Quanto queres pôr de parte este mês?"),
                porque: String(localized: "Escreve 0 se este mês não vais."),
                noPedido: "Férias: quer pôr de parte"
            ))
        default:
            break
        }
        if (4...6).contains(mes) {
            perguntas.append(PerguntaDoMes(
                id: "irs",
                texto: String(localized: "É altura do IRS. Contas receber ou pagar?"),
                porque: String(localized: "Um reembolso pode ir direto para um objetivo; um pagamento tem de caber no mês."),
                tipo: .escolha([
                    .init(id: "receber", titulo: String(localized: "Receber reembolso"), tituloNoPedido: "Conta receber reembolso do IRS"),
                    .init(id: "pagar", titulo: String(localized: "Pagar"), tituloNoPedido: "Vai ter de pagar IRS"),
                    .init(id: "naoSei", titulo: String(localized: "Ainda não sei"), tituloNoPedido: "Ainda não sabe"),
                ]),
                noPedido: "IRS"
            ))
        }

        // Metas com prazo: o que falta por mês para chegar a tempo.
        for meta in c.metasComPrazo.prefix(2) {
            perguntas.append(PerguntaDoMes(
                id: "meta:\(meta.nome)",
                texto: String(localized: "Para chegares à meta \(meta.nome) a tempo faltam \(FormatadorDeMoeda.texto(meta.porMes)) por mês. Contamos com isso?"),
                porque: String(localized: "Se não der este mês, a Lume não te obriga — só avisa."),
                tipo: .escolha([
                    .init(id: "sim", titulo: String(localized: "Sim, contar com isso"), tituloNoPedido: "Sim, reservar esse valor"),
                    .init(id: "menos", titulo: String(localized: "Este mês, menos"), tituloNoPedido: "Este mês, reservar menos"),
                ]),
                noPedido: "Meta \(meta.nome): faltam \(PedidoDeDivisao.euros(meta.porMes)) € por mês para chegar a tempo"
            ))
        }

        // Rendimento fixo que veio diferente do habitual.
        if !c.rendimento.variavel, let habitual = c.rendimento.habitual, habitual > .zero {
            let diferenca = c.rendimento.recebido - habitual
            if abs(diferenca) >= max(habitual / 20, 10) {
                perguntas.append(PerguntaDoMes(
                    id: "extra",
                    texto: diferenca > .zero
                        ? String(localized: "Recebeste mais \(FormatadorDeMoeda.texto(diferenca)) do que o habitual. Foi um extra?")
                        : String(localized: "Recebeste menos \(FormatadorDeMoeda.texto(abs(diferenca))) do que o habitual. É só este mês?"),
                    porque: String(localized: "Um extra pontual não deve subir os limites de todos os meses."),
                    tipo: .escolha([
                        .init(id: "pontual", titulo: String(localized: "Sim, só este mês"), tituloNoPedido: "É pontual, só este mês"),
                        .init(id: "novo", titulo: String(localized: "É o meu novo valor"), tituloNoPedido: "É o novo valor habitual"),
                    ]),
                    noPedido: "Recebeu \(PedidoDeDivisao.euros(c.rendimento.recebido)) €, o habitual é \(PedidoDeDivisao.euros(habitual)) €"
                ))
            }
        }

        perguntas.append(PerguntaDoMes(
            id: "diferente",
            texto: String(localized: "Há alguma coisa diferente este mês?"),
            porque: String(localized: "Um aniversário, uma revisão do carro, uma visita — tudo ajuda."),
            tipo: .texto,
            noPedido: "Nota da pessoa sobre este mês"
        ))
        return perguntas
    }

    private static func reserva(id: String, texto: String, porque: String, noPedido: String) -> PerguntaDoMes {
        PerguntaDoMes(id: id, texto: texto, porque: porque, tipo: .valor, noPedido: noPedido)
    }

    /// O que as respostas pedem pôr de parte (aulas, Natal, férias), em euros.
    static func reservado(_ respostas: [String: String]) -> Decimal {
        ["aulas", "natal", "ferias"].reduce(Decimal.zero) { soma, id in
            soma + (respostas[id].flatMap { AjusteDaDivisao.decimal($0) } ?? .zero)
        }
    }

    /// Quanto mudar o limite de uma categoria pela resposta deste mês.
    static func fatorDoLimite(_ categoria: String, _ respostas: [String: String]) -> Decimal {
        switch (respostas["limite:\(categoria)"], respostas["sobrou:\(categoria)"]) {
        case ("aumentar", _): Decimal(string: "1.15")!
        case ("apertar", _): Decimal(string: "0.9")!
        case (_, "baixar"): Decimal(string: "0.85")!
        default: 1
        }
    }
}

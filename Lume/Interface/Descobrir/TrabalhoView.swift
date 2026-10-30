import SwiftData
import SwiftUI

/// "Trabalho e empresa": recibos verdes ou sociedade, os guias e a gestão
/// do dinheiro da atividade.
struct TrabalhoView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(EstadoDoDescobrir.self) private var estado
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @Query private var transacoes: [Transacao]

    @State private var faturacao: Decimal = 30_000
    @State private var despesas: Decimal = 3_000
    /// Onde estas escolhas viviam antes: passam para o perfil, que entra na
    /// cópia de segurança (e o "primeiro ano" é a mesma pergunta do questionário).
    @AppStorage("atividadePrimeiroAno") private var primeiroAnoAntigo = false
    @AppStorage("contaDaAtividade") private var contaAntiga = ""

    private var primeiroAno: Bool {
        if case .booleano(let valor) = estado.respostas["primeiroAnoDeAtividade"] { return valor }
        return false
    }

    /// O `Conta.id` da conta onde entra o dinheiro da atividade.
    private var contaDaAtividade: String {
        if case .texto(let id) = estado.respostas["contaDaAtividade"] { return id }
        return ""
    }

    private func gravar(_ campo: String, _ valor: ValorDeResposta?) {
        let perfil = PerfilFinanceiro.atual(em: contexto)
        var respostas = perfil.respostas
        respostas[campo] = valor
        perfil.respostas = respostas
        try? contexto.save()
    }

    private func migrar() {
        if primeiroAnoAntigo {
            if estado.respostas["primeiroAnoDeAtividade"] == nil { gravar("primeiroAnoDeAtividade", .booleano(true)) }
            primeiroAnoAntigo = false
        }
        if !contaAntiga.isEmpty {
            if estado.respostas["contaDaAtividade"] == nil { gravar("contaDaAtividade", .texto(contaAntiga)) }
            contaAntiga = ""
        }
    }

    private var parametros: [String: Decimal] { estado.pacote?.parametros ?? [:] }
    private var entrada: EntradaDeAtividade {
        EntradaDeAtividade(faturacaoAnual: faturacao, despesasAnuais: despesas, primeiroAno: primeiroAno)
    }

    var body: some View {
        EcraDoDescobrir(titulo: String(localized: "Trabalho e empresa"), tema: .trabalho, explicacao: BotaoDeExplicacao(titulo: "Trabalho e empresa", pontos: [
            PontoDeExplicacao("scalemass", "Recibos verdes ou empresa", "Compara o líquido por ano nos dois regimes, com a faturação e as despesas que indicares. A seta marca o que fica com mais."),
            PontoDeExplicacao("building.columns", "Conta da atividade", "Escolhe a conta onde recebes da atividade. A Lume vê o que entrou este ano e calcula quanto pôr de lado por mês para impostos e Segurança Social."),
        ])) {
            simulador
                .exigePlus(.simuladores)
                .entrada(0)
            gerirAtividade.entrada(1)
            ConteudoDoTema(tema: .trabalho, ordemInicial: 2)
            NotaDeRodape("Em casos complexos, fala com um contabilista certificado.", simbolo: "person.crop.circle.badge.questionmark")
        }
        .onAppear(perform: migrar)
    }

    // MARK: - Simulador

    private var simulador: some View {
        let recibos = SimuladorDeAtividade.recibosVerdes(entrada, parametros: parametros)
        let sociedade = SimuladorDeAtividade.sociedade(entrada, parametros: parametros)
        let melhor: String? = {
            guard let recibos, let sociedade, recibos.liquido != sociedade.liquido else { return nil }
            return recibos.liquido > sociedade.liquido ? "Recibos verdes" : "Sociedade"
        }()
        return SeccaoDoDescobrir(titulo: "Recibos verdes ou empresa?") {
            VStack(spacing: 14) {
                linhaDeValor("Faturação por ano", $faturacao)
                Divisoria(recuo: 0)
                linhaDeValor("Despesas por ano", $despesas)
                Divisoria(recuo: 0)
                Toggle("Primeiro ano de atividade", isOn: Binding(
                    get: { primeiroAno },
                    set: { gravar("primeiroAnoDeAtividade", .booleano($0)) }
                ))
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .tint(Tema.dourado)
            }
            .padding(20)
            .cartao()

            HStack(alignment: .top, spacing: 12) {
                cartaoDeResultado("Recibos verdes", recibos, imposto: "IRS", melhor: melhor == "Recibos verdes")
                cartaoDeResultado("Sociedade", sociedade, imposto: "IRC", melhor: melhor == "Sociedade")
            }
            .animation(Tema.Movimento.mola, value: melhor)
            .padding(.top, 2)

        }
    }

    private func linhaDeValor(_ titulo: LocalizedStringKey, _ valor: Binding<Decimal>) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
            Spacer()
            CampoDeEuros(valor: valor, largura: 130)
        }
    }

    private func cartaoDeResultado(_ titulo: String, _ resultado: ResultadoDeAtividade?, imposto: String, melhor: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 4) {
                Legenda(titulo)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if melhor {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Tema.castanho)
                        .frame(width: 22, height: 22)
                        .background(Tema.cafe, in: Circle())
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityLabel("Fica com mais")
                }
            }
            .frame(height: 22)
            if let resultado {
                VStack(alignment: .leading, spacing: 2) {
                    ValorEmEuros(valor: resultado.liquido, tamanho: 22, emEuros: true)
                    Text(melhor ? String(localized: "líquido por ano · fica mais") : String(localized: "líquido por ano"))
                        .font(Tema.fonte(11))
                        .foregroundStyle(Tema.tintaSuave)
                }
                Divisoria(recuo: 0)
                valor(String(localized: "\(imposto) estimado"), resultado.irsEstimado)
                if resultado.segurancaSocial > 0 {
                    valor(String(localized: "Segurança Social"), resultado.segurancaSocial)
                }
                valor(String(localized: "Pôr de lado / mês"), resultado.reservaMensal)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(resultado.pressupostos, id: \.self) { pressuposto in
                        Text(pressuposto)
                            .font(Tema.fonte(11))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 2)
            } else {
                Text("Faltam os parâmetros deste ano.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .cartao()
        .overlay {
            RoundedRectangle(cornerRadius: Tema.Raio.cartao)
                .strokeBorder(melhor ? Tema.castanho.opacity(0.5) : .clear, lineWidth: 1.5)
        }
    }

    private func valor(_ titulo: String, _ quantia: Decimal) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
            Text(FormatadorDeMoeda.emEuros(quantia))
                .font(Tema.fonte(14, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .contentTransition(.numericText())
        }
    }

    // MARK: - Gerir a atividade

    private var conta: Conta? { contas.first { $0.id.uuidString == contaDaAtividade } }

    /// O que entrou na conta da atividade este ano.
    private var recebidoEsteAno: Decimal {
        guard let conta else { return 0 }
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        return transacoes
            .filter { $0.conta?.id == conta.id && $0.tipo == .receita && calendario.component(.year, from: $0.data) == ano }
            .reduce(Decimal.zero) { $0 + abs($1.valor) }
    }

    /// A reserva mensal, a partir do ritmo do ano (o recebido até agora,
    /// levado a 12 meses).
    private var reserva: Decimal? {
        let mes = Decimal(Calendar.current.component(.month, from: .now))
        guard recebidoEsteAno > 0 else { return nil }
        let anual = recebidoEsteAno / mes * 12
        let entrada = EntradaDeAtividade(faturacaoAnual: anual, despesasAnuais: 0, primeiroAno: primeiroAno)
        return SimuladorDeAtividade.recibosVerdes(entrada, parametros: parametros)?.reservaMensal
    }

    private var gerirAtividade: some View {
        SeccaoDoDescobrir(titulo: "Gerir a atividade") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Conta da atividade")
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                    Spacer()
                    SeletorDeFormulario(titulo: "Conta da atividade", selecao: Binding(
                        get: { contaDaAtividade },
                        set: { gravar("contaDaAtividade", $0.isEmpty ? nil : .texto($0)) }
                    ), texto: contas.first { $0.id.uuidString == contaDaAtividade }?.nome ?? String(localized: "Nenhuma")) {
                        Text("Nenhuma").tag("")
                        ForEach(contas) { conta in
                            Text(conta.nome).tag(conta.id.uuidString)
                        }
                    }
                    .fixedSize()
                }
                if conta != nil {
                    Divisoria(recuo: 0)
                    HStack {
                        Text("Recebido este ano")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                        Spacer()
                        Text(FormatadorDeMoeda.emEuros(recebidoEsteAno))
                            .font(Tema.fonte(15, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tinta)
                    }
                    if let reserva {
                        // O valor é o dado; o "para quê" está no ⓘ.
                        HStack {
                            Text("Pôr de lado por mês")
                                .font(Tema.fonte(14))
                                .foregroundStyle(Tema.tintaSuave)
                            Spacer()
                            Text("~\(FormatadorDeMoeda.textoInteiroAgrupado(reserva)) €")
                                .font(Tema.fonte(15, .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Tema.castanho)
                        }
                    }
                } else {
                    Text("Escolhe-a e a Lume calcula quanto pôr de lado.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
            .cartao()
        }
    }
}

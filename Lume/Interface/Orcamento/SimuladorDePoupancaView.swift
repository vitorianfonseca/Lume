import SwiftData
import SwiftUI

/// "Quanto preciso de poupar por mês para ter X quando tiver Y anos?"
/// As contas são do `SimuladorDePoupanca`; daqui sai, se quiseres, um
/// objetivo com o valor e o prazo certos.
struct SimuladorDePoupancaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Query private var definicoes: [DefinicoesDoMes]

    enum Prazo: Hashable { case idade, anos }

    enum Onde: Double, CaseIterable, Hashable {
        case parado = 0, deposito = 0.02, investido = 0.05

        var titulo: String {
            switch self {
            case .parado: String(localized: "Conta à ordem ou mealheiro")
            case .deposito: String(localized: "Depósito a prazo ou Certificados")
            case .investido: String(localized: "Investido a longo prazo")
            }
        }

        var detalhe: String {
            switch self {
            case .parado: String(localized: "Sem juros")
            case .deposito: String(localized: "Cerca de 2% ao ano")
            case .investido: String(localized: "Cerca de 5% ao ano, com risco: pode valer menos")
            }
        }
    }

    @State private var objetivo: Decimal = 10_000
    @State private var jaTens: Decimal = .zero
    @State private var prazo: Prazo = .anos
    @State private var idade = 30
    @State private var anos = 5
    @State private var onde: Onde = .deposito
    @State private var nascimento: Date?
    @State private var criou = 0

    private var idadeAtual: Int? {
        nascimento.flatMap { Calendar.current.dateComponents([.year], from: $0, to: .now).year }
    }

    private var meses: Int? {
        switch prazo {
        case .anos: anos * 12
        case .idade: nascimento.flatMap { SimuladorDePoupanca.meses(ate: idade, nascimento: $0, hoje: .now) }
        }
    }

    private var resultado: SimuladorDePoupanca.Resultado? {
        meses.flatMap { SimuladorDePoupanca.calcular(objetivo: objetivo, jaTens: jaTens, meses: $0, taxaAnual: Decimal(onde.rawValue)) }
    }

    private var rendimento: Decimal? {
        let c = Calendar.current
        let ano = c.component(.year, from: .now), mes = c.component(.month, from: .now)
        let valor = definicoes.first { $0.ano == ano && $0.mes == mes }?.rendimentoEsperado ?? .zero
        return valor > .zero ? valor : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CabecalhoDeEcra(legenda: "Simulador", titulo: "Quanto preciso de poupar?", aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")

                VStack(spacing: 0) {
                    linha(String(localized: "Quero ter")) { CampoDeEuros(valor: $objetivo, largura: 130) }
                    Divider().overlay(Tema.separador)
                    linha(String(localized: "Já tenho")) { CampoDeEuros(valor: $jaTens, largura: 130) }
                }
                .padding(.horizontal, 16)
                .cartao()

                VStack(alignment: .leading, spacing: 12) {
                    Legenda("Quando")
                    if nascimento != nil {
                        SeletorSegmentado(opcoes: [Prazo.idade, .anos], escolhida: $prazo) {
                            $0 == .idade ? String(localized: "Com uma idade") : String(localized: "Daqui a uns anos")
                        }
                    }
                    if prazo == .idade, let idadeAtual {
                        Stepper(value: $idade, in: (idadeAtual + 1)...90) {
                            Text("Quando tiver \(idade) anos")
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                        }
                    } else {
                        Stepper(value: $anos, in: 1...50) {
                            Text(anos == 1 ? String(localized: "Daqui a 1 ano") : String(localized: "Daqui a \(anos) anos"))
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                        }
                    }
                    if nascimento == nil {
                        Text("Para escolher pela idade, diz a tua data de nascimento no questionário do Descobrir.")
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                .padding(16)
                .cartao()

                VStack(alignment: .leading, spacing: 8) {
                    Legenda("Onde fica o dinheiro")
                    ForEach(Onde.allCases, id: \.self) { opcao in
                        Button { withAnimation(Tema.Movimento.rapido) { onde = opcao } } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(opcao.titulo)
                                        .font(Tema.fonte(15, onde == opcao ? .semibold : .regular))
                                        .foregroundStyle(Tema.tinta)
                                    Text(opcao.detalhe)
                                        .font(Tema.fonte(12))
                                        .foregroundStyle(Tema.tintaSuave)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: onde == opcao ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18))
                                    .foregroundStyle(onde == opcao ? Tema.ouro : AnyShapeStyle(Tema.placeholder))
                            }
                            .padding(.horizontal, 16)
                            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                            .contentShape(Rectangle())
                            .cartao(onde == opcao ? Tema.areia : Tema.superficie, raio: Tema.Raio.campo)
                        }
                        .buttonStyle(EscalaAoTocar())
                        .sensoryFeedback(.selection, trigger: onde == opcao) { _, novo in novo }
                        .accessibilityAddTraits(onde == opcao ? [.isSelected] : [])
                    }
                }

                cartaoDoResultado

                if let resultado {
                    BotaoLume(titulo: "Criar objetivo com este plano", simbolo: "target") { criarObjetivo(resultado) }
                }

                NotaDeRodape("Uma simulação simples: os juros não são garantidos e não contam com impostos nem com a inflação.")
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: criou)
        .onAppear(perform: carregarNascimento)
    }

    @ViewBuilder
    private var cartaoDoResultado: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let resultado {
                Legenda("Precisas de pôr de parte")
                ValorEmEuros(valor: resultado.porMes, tamanho: 38)
                    .numeroAnimado(resultado.porMes)
                Text("por mês, durante \(duracao(resultado.meses))")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.tintaSuave)
                Text("Do teu bolso: \(FormatadorDeMoeda.texto(resultado.doTeuBolso)) · Juros: \(FormatadorDeMoeda.texto(resultado.juros))")
                    .font(Tema.fonte(13))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tintaSuave)
                if let rendimento {
                    let fracao = Int(((resultado.porMes / rendimento * 100) as NSDecimalNumber).doubleValue.rounded())
                    Text(fracao > RespostasDaDivisao.poupancaMaxima
                         ? String(localized: "São \(fracao)% do que recebes por mês: é muito. Experimenta mais tempo ou um valor mais baixo.")
                         : String(localized: "São \(fracao)% do que recebes por mês."))
                        .font(Tema.fonte(13, .medium))
                        .foregroundStyle(fracao > RespostasDaDivisao.poupancaMaxima ? Tema.aviso : Tema.castanho)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if (meses ?? 0) > 0, jaTens >= objetivo, objetivo > .zero {
                Text("Já tens o suficiente. Não precisas de pôr mais nada de parte.")
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
            } else {
                Text("Escreve quanto queres ter e quando.")
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .cartaoCafe()
        .animation(Tema.Movimento.suave, value: resultado)
    }

    private func linha(_ titulo: String, @ViewBuilder campo: () -> some View) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
            Spacer(minLength: 8)
            campo()
        }
        .padding(.vertical, 10)
    }

    /// "8 anos e 4 meses", "6 meses".
    private func duracao(_ meses: Int) -> String {
        let anos = meses / 12, resto = meses % 12
        let textoAnos = anos == 1 ? String(localized: "1 ano") : String(localized: "\(anos) anos")
        let textoMeses = resto == 1 ? String(localized: "1 mês") : String(localized: "\(resto) meses")
        if anos == 0 { return textoMeses }
        if resto == 0 { return textoAnos }
        return String(localized: "\(textoAnos) e \(textoMeses)")
    }

    private func carregarNascimento() {
        guard nascimento == nil,
              case .data(let data) = PerfilFinanceiro.atual(em: contexto).respostas["dataDeNascimento"] else { return }
        nascimento = data
        prazo = .idade
        if let idadeAtual { idade = max(idadeAtual + 5, 30) }
    }

    private func criarObjetivo(_ resultado: SimuladorDePoupanca.Resultado) {
        let prazo = Calendar.current.date(byAdding: .month, value: resultado.meses, to: .now)
        let nome = self.prazo == .idade && nascimento != nil
            ? String(localized: "\(FormatadorDeMoeda.texto(objetivo)) aos \(idade) anos")
            : String(localized: "\(FormatadorDeMoeda.texto(objetivo)) em \(duracao(resultado.meses))")
        contexto.insert(Meta(nome: nome, valorAlvo: objetivo, valorPoupado: jaTens, dataLimite: prazo, simbolo: "banknote.fill"))
        try? contexto.save()
        criou += 1
        dismiss()
    }
}

#Preview {
    SimuladorDePoupancaView()
        .modelContainer(ContentorDeDados.emMemoria())
}

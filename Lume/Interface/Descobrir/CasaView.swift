import SwiftUI

/// "Casa": a prestação do crédito, o IMT Jovem, os guias e os apoios.
struct CasaView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(EstadoDoDescobrir.self) private var estado

    @State private var capital: Decimal = 150_000
    @State private var taxaPercentual: Decimal = 3
    @State private var anos = 30
    @State private var preco: Decimal = 250_000
    @State private var primeiraHabitacao = true

    /// A idade vem do questionário (data de nascimento), se respondida.
    private var idade: Int? { estado.idade() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: "Casa", aoVoltar: { dismiss() }) {
                    IconeDeTema(tema: .casa, lado: 48)
                }
                VStack(alignment: .leading, spacing: 24) {
                    prestacao
                    imtJovem
                }
                .exigePlus(.simuladores)
                ConteudoDoTema(tema: .casa)
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.fundo)
        .navigationTitle("Casa")
        .toolbar(.hidden, for: .navigationBar)
    }

    private var prestacao: some View {
        let valor = SimuladorDeCasa.prestacao(capital: capital, taxaAnual: taxaPercentual / 100, anos: anos)
        let total = valor * Decimal(anos * 12)
        let juros = max(total - capital, 0)
        return VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "Prestação do crédito")
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Pagas por mês")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                    ValorEmEuros(valor: valor, tamanho: 40, emEuros: true)
                        .animation(.snappy, value: valor)
                    Text("\(FormatadorDeMoeda.textoInteiroAgrupado(total)) € no total, dos quais \(FormatadorDeMoeda.textoInteiroAgrupado(juros)) € de juros")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tema.cafe)

                VStack(spacing: 14) {
                    linha("Valor do empréstimo") { CampoDeEuros(valor: $capital, largura: 140) }
                    Divisoria(recuo: 0)
                    linha("Taxa anual (TAN)") {
                        HStack(spacing: 6) {
                            TextField("3", value: $taxaPercentual, format: .number.precision(.fractionLength(0...3)).locale(FormatadorDeMoeda.localidade))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .font(Tema.fonte(15, .semibold))
                                .monospacedDigit()
                                .padding(.horizontal, 10)
                                .frame(width: 72, height: 36)
                                .background(Tema.bege, in: RoundedRectangle(cornerRadius: 10))
                            Text("%").font(Tema.fonte(15, .medium)).foregroundStyle(Tema.tintaSuave)
                        }
                    }
                    Divisoria(recuo: 0)
                    linha("Prazo") {
                        HStack(spacing: 10) {
                            BotaoRedondo(simbolo: "minus", rotulo: "Menos um ano") { if anos > 5 { anos -= 1 } }
                                .disabled(anos <= 5)
                            Text("\(anos) anos")
                                .font(Tema.fonte(15, .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Tema.tinta)
                                .contentTransition(.numericText())
                                .frame(minWidth: 64)
                            BotaoRedondo(simbolo: "plus", rotulo: "Mais um ano") { if anos < 40 { anos += 1 } }
                                .disabled(anos >= 40)
                        }
                        .animation(.snappy, value: anos)
                        .sensoryFeedback(.selection, trigger: anos)
                    }
                    Text("Sem seguros nem comissões. Compara sempre a TAEG das propostas.")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 2)
                }
                .padding(20)
            }
            .clipShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
            .cartao()
        }
    }

    private func linha<Valor: View>(_ titulo: LocalizedStringKey, @ViewBuilder valor: () -> Valor) -> some View {
        HStack {
            Text(titulo).font(Tema.fonte(15)).foregroundStyle(Tema.tinta)
            Spacer(minLength: 8)
            valor()
        }
    }

    private var imtJovem: some View {
        let isento = idade.flatMap {
            SimuladorDeCasa.imtJovemIsento(preco: preco, idade: $0, primeiraHabitacao: primeiraHabitacao, parametros: estado.pacote?.parametros ?? [:])
        }
        return VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "IMT Jovem")
            VStack(alignment: .leading, spacing: 14) {
                linha("Preço da casa") { CampoDeEuros(valor: $preco, largura: 140) }
                Divisoria(recuo: 0)
                Toggle("Primeira habitação própria", isOn: $primeiraHabitacao)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .tint(Tema.dourado)
                resultadoDoIMT(isento)
                    .padding(.top, 4)
            }
            .padding(20)
            .cartao()
        }
    }

    @ViewBuilder
    private func resultadoDoIMT(_ isento: Bool?) -> some View {
        let (simbolo, texto, destaque): (String, String, Bool) =
            if idade == nil {
                ("questionmark.circle", String(localized: "Responde à data de nascimento no questionário de Apoios para saber."), false)
            } else if let isento {
                isento
                    ? ("checkmark.seal.fill", String(localized: "Ficas isento de IMT e Imposto do Selo (estimativa)."), true)
                    : ("xmark.seal", String(localized: "Não ficas isento por completo."), false)
            } else {
                ("exclamationmark.circle", String(localized: "Faltam os parâmetros deste ano."), false)
            }
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: simbolo)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Tema.castanho)
                .contentTransition(.symbolEffect(.replace))
            Text(texto)
                .font(Tema.fonte(14, .medium))
                .foregroundStyle(Tema.tinta)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(destaque ? Tema.cafe : Tema.bege, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .animation(.snappy, value: isento)
    }
}

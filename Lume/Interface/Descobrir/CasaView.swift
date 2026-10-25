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
    private var idade: Int? {
        let completas = estado.respostas.comDerivados(hoje: .now, calendario: .current)
        guard case .numero(let valor) = completas["idade"] else { return nil }
        return (valor as NSDecimalNumber).intValue
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: "Casa", aoVoltar: { dismiss() })
                prestacao
                imtJovem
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
        return VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "Prestação do crédito")
            VStack(spacing: 12) {
                HStack {
                    Text("Valor do empréstimo").font(Tema.fonte(15)).foregroundStyle(Tema.tinta)
                    Spacer()
                    CampoDeEuros(valor: $capital, largura: 140)
                }
                HStack {
                    Text("Taxa anual (TAN)").font(Tema.fonte(15)).foregroundStyle(Tema.tinta)
                    Spacer()
                    TextField("3", value: $taxaPercentual, format: .number.precision(.fractionLength(0...3)).locale(FormatadorDeMoeda.localidade))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(Tema.fonte(15, .semibold))
                        .padding(.horizontal, 10)
                        .frame(width: 80, height: 36)
                        .background(Tema.bege, in: RoundedRectangle(cornerRadius: 10))
                    Text("%").font(Tema.fonte(15)).foregroundStyle(Tema.tintaSuave)
                }
                Stepper("Prazo: \(anos) anos", value: $anos, in: 5...40)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                Rectangle().fill(Tema.separador).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text("Prestação por mês").font(Tema.fonte(14)).foregroundStyle(Tema.tintaSuave)
                    Spacer()
                    Text(FormatadorDeMoeda.texto(valor))
                        .font(Tema.fonte(22, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                }
                Text("Sem seguros nem comissões. Compara sempre a TAEG das propostas.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .cartao()
        }
    }

    private var imtJovem: some View {
        let isento = idade.flatMap {
            SimuladorDeCasa.imtJovemIsento(preco: preco, idade: $0, primeiraHabitacao: primeiraHabitacao, parametros: estado.pacote?.parametros ?? [:])
        }
        return VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "IMT Jovem")
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Preço da casa").font(Tema.fonte(15)).foregroundStyle(Tema.tinta)
                    Spacer()
                    CampoDeEuros(valor: $preco, largura: 140)
                }
                Toggle("Primeira habitação própria", isOn: $primeiraHabitacao)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .tint(Tema.dourado)
                Rectangle().fill(Tema.separador).frame(height: 1)
                Group {
                    if idade == nil {
                        Text("Responde à data de nascimento no questionário de Apoios para saber.")
                            .foregroundStyle(Tema.tintaSuave)
                    } else if let isento {
                        Label(isento ? "Isento de IMT e Imposto do Selo (estimativa)" : "Não fica isento por completo",
                              systemImage: isento ? "checkmark.seal" : "xmark.seal")
                            .foregroundStyle(isento ? Tema.positivo : Tema.tinta)
                    } else {
                        Text("Faltam os parâmetros deste ano.")
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                .font(Tema.fonte(14, .medium))
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .cartao()
        }
    }
}

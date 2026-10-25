import SwiftData
import SwiftUI

/// "Trabalho e empresa": recibos verdes ou sociedade, os guias e a gestão
/// do dinheiro da atividade.
struct TrabalhoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(EstadoDoDescobrir.self) private var estado
    @Query(sort: \Conta.nome) private var contas: [Conta]
    @Query private var transacoes: [Transacao]

    @State private var faturacao: Decimal = 30_000
    @State private var despesas: Decimal = 3_000
    @AppStorage("atividadePrimeiroAno") private var primeiroAno = false
    /// O `Conta.id` da conta onde entra o dinheiro da atividade.
    @AppStorage("contaDaAtividade") private var contaDaAtividade = ""

    private var parametros: [String: Decimal] { estado.pacote?.parametros ?? [:] }
    private var entrada: EntradaDeAtividade {
        EntradaDeAtividade(faturacaoAnual: faturacao, despesasAnuais: despesas, primeiroAno: primeiroAno)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: "Trabalho e empresa", aoVoltar: { dismiss() })
                simulador
                gerirAtividade
                ConteudoDoTema(tema: .trabalho)
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.fundo)
        .navigationTitle("Trabalho")
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Simulador

    private var simulador: some View {
        VStack(alignment: .leading, spacing: 14) {
            TituloDeSeccao(titulo: "Recibos verdes ou empresa?")
            VStack(spacing: 12) {
                linhaDeValor("Faturação por ano", $faturacao)
                linhaDeValor("Despesas por ano", $despesas)
                Toggle("Primeiro ano de atividade", isOn: $primeiroAno)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .tint(Tema.dourado)
            }
            .padding(16)
            .cartao()

            HStack(alignment: .top, spacing: 10) {
                cartaoDeResultado("Recibos verdes", SimuladorDeAtividade.recibosVerdes(entrada, parametros: parametros), imposto: "IRS")
                cartaoDeResultado("Sociedade", SimuladorDeAtividade.sociedade(entrada, parametros: parametros), imposto: "IRC")
            }

            Text("Em casos complexos, fala com um contabilista certificado.")
                .font(Tema.fonte(13, .medium))
                .foregroundStyle(Tema.castanho)
        }
    }

    private func linhaDeValor(_ titulo: String, _ valor: Binding<Decimal>) -> some View {
        HStack {
            Text(titulo)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
            Spacer()
            CampoDeEuros(valor: valor, largura: 130)
        }
    }

    private func cartaoDeResultado(_ titulo: String, _ resultado: ResultadoDeAtividade?, imposto: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Legenda(titulo)
            if let resultado {
                VStack(alignment: .leading, spacing: 2) {
                    Text(FormatadorDeMoeda.texto(resultado.liquido))
                        .font(Tema.fonte(19, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                    Text("líquido por ano")
                        .font(Tema.fonte(11))
                        .foregroundStyle(Tema.tintaSuave)
                }
                valor("\(imposto) estimado", resultado.irsEstimado)
                if resultado.segurancaSocial > 0 {
                    valor("Segurança Social", resultado.segurancaSocial)
                }
                valor("Pôr de lado / mês", resultado.reservaMensal)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(resultado.pressupostos, id: \.self) { pressuposto in
                        Text("· \(pressuposto)")
                            .font(Tema.fonte(11))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                Text("Faltam os parâmetros deste ano.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .cartao()
    }

    private func valor(_ titulo: String, _ quantia: Decimal) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(titulo)
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
            Text(FormatadorDeMoeda.texto(quantia))
                .font(Tema.fonte(14, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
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
        VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "Gerir a atividade")
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Conta da atividade")
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                    Spacer()
                    Picker("Conta da atividade", selection: $contaDaAtividade) {
                        Text("Nenhuma").tag("")
                        ForEach(contas) { conta in
                            Text(conta.nome).tag(conta.id.uuidString)
                        }
                    }
                    .labelsHidden()
                    .tint(Tema.castanho)
                }
                if conta != nil {
                    Rectangle().fill(Tema.separador).frame(height: 1)
                    HStack {
                        Text("Recebido este ano")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                        Spacer()
                        Text(FormatadorDeMoeda.texto(recebidoEsteAno))
                            .font(Tema.fonte(15, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tinta)
                    }
                    if let reserva {
                        Text("Põe de lado ~\(FormatadorDeMoeda.textoInteiroAgrupado(reserva)) €/mês para impostos e Segurança Social.")
                            .font(Tema.fonte(14, .medium))
                            .foregroundStyle(Tema.castanho)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("Escolhe a conta onde recebes da atividade para a Lume calcular quanto pôr de lado.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .cartao()
        }
    }
}

import SwiftData
import SwiftUI

/// O segmento Dívidas do Planear: o que deves, o que pagas por mês, e um
/// plano para sair — bola de neve ou avalanche.
struct DividasView: View {
    let rendimentoDoMes: Decimal

    @Environment(\.modelContext) private var contexto
    @Query(sort: \Divida.criadaEm) private var dividas: [Divida]

    @State private var metodo = MetodoDeDividas.avalanche
    @State private var extraMensal: Decimal = 0
    @State private var aCriar = false
    @State private var emEdicao: Divida?

    private var totalEmDivida: Decimal { dividas.reduce(Decimal.zero) { $0 + $1.saldo } }
    private var totalPorMes: Decimal { dividas.reduce(Decimal.zero) { $0 + $1.prestacao } }
    private var fracionados: Int { dividas.filter { $0.tipo == .fracionado }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if dividas.isEmpty {
                EstadoVazio(ilustracao: .cartoes, titulo: String(localized: "Sem dívidas registadas"),
                            texto: String(localized: "Junta créditos, cartões e compras a prestações para ver quanto custam e quando ficas livre."))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)
            } else {
                resumo
                if fracionados >= 2 { alertaDeFracionados }
                lista
                plano
                    .exigePlus(.planoDeDividas)
            }
            BotaoLume(titulo: "Adicionar dívida", simbolo: "plus", estilo: dividas.isEmpty ? .principal : .secundario) {
                aCriar = true
            }
        }
        .sheet(isPresented: $aCriar) { NovaDividaView(divida: nil) }
        .sheet(item: $emEdicao) { NovaDividaView(divida: $0) }
    }

    // MARK: - Resumo

    private var resumo: some View {
        VStack(alignment: .leading, spacing: 14) {
            Legenda("Dívidas")
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Deves")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                    ValorEmEuros(valor: totalEmDivida, tamanho: 26)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Pagas por mês")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                    Text(FormatadorDeMoeda.texto(totalPorMes))
                        .font(Tema.fonte(17, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                }
            }
            if rendimentoDoMes > 0 {
                let fracao = (totalPorMes / rendimentoDoMes as NSDecimalNumber).doubleValue
                VStack(alignment: .leading, spacing: 6) {
                    BarraDeProgresso(fracao: fracao, comEstado: true)
                    Text("\(Int((fracao * 100).rounded()))% do rendimento já comprometido")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    private var alertaDeFracionados: some View {
        Label("Tens \(fracionados) pagamentos fracionados ao mesmo tempo. Somados, pesam como um crédito.",
              systemImage: "exclamationmark.triangle")
            .font(Tema.fonte(13, .medium))
            .foregroundStyle(Tema.aviso)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tema.fundoDoAviso, in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
    }

    // MARK: - Lista

    private var lista: some View {
        VStack(spacing: 0) {
            ForEach(Array(dividas.enumerated()), id: \.element.id) { indice, divida in
                if indice > 0 {
                    Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 60)
                }
                Button { emEdicao = divida } label: {
                    HStack(spacing: 12) {
                        Image(systemName: divida.tipo.simbolo)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Tema.castanho)
                            .frame(width: 34, height: 34)
                            .background(Tema.bege, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(divida.nome)
                                .font(Tema.fonte(15, .medium))
                                .foregroundStyle(Tema.tinta)
                            Text("\(FormatadorDeMoeda.texto(divida.prestacao))/mês · dia \(divida.diaDoMes)")
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                        Spacer()
                        Text(FormatadorDeMoeda.texto(divida.saldo))
                            .font(Tema.fonte(15, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tinta)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(EscalaAoTocar())
                .contextMenu {
                    Button("Eliminar dívida", role: .destructive) {
                        contexto.delete(divida)
                        try? contexto.save()
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .cartao()
    }

    // MARK: - Plano

    private var plano: some View {
        let resultado = PlanoDeDividas.simular(dividas.map(\.paraPlano), extraMensal: extraMensal, metodo: metodo, inicio: .now, calendario: .current)
        return VStack(alignment: .leading, spacing: 14) {
            Text("Plano para sair")
                .font(Tema.fonte(17, .semibold))
                .foregroundStyle(Tema.tinta)
            SeletorSegmentado(opcoes: MetodoDeDividas.allCases, escolhida: $metodo, titulo: \.titulo)
            Text(metodo == .avalanche
                 ? String(localized: "Primeiro a taxa mais alta: pagas menos juros.")
                 : String(localized: "Primeiro a dívida mais pequena: vitórias rápidas."))
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
            HStack {
                Text("Extra por mês")
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                Spacer()
                CampoDeEuros(valor: $extraMensal)
            }
            Rectangle().fill(Tema.separador).frame(height: 1)
            if let resultado {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Livre em \(resultado.dataLivre.formatted(.dateTime.month(.wide).year().locale(FormatadorDeMoeda.localidade)))")
                        .font(Tema.fonte(20, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("\(resultado.meses) meses · juros \(FormatadorDeMoeda.texto(resultado.jurosTotais))")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                }
            } else {
                Label("As prestações não cobrem os juros", systemImage: "exclamationmark.triangle")
                    .font(Tema.fonte(14, .medium))
                    .foregroundStyle(Tema.aviso)
            }
            Text("Estimativa: juros mensais sobre o saldo, sem comissões nem seguros.")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }
}

import SwiftData
import SwiftUI

/// "Recupera": dinheiro que pode estar à tua espera — uma lista de
/// verificações para ir marcando, mais as subscrições esquecidas.
struct RecuperaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Environment(EstadoDoDescobrir.self) private var estado
    @Query private var estados: [EstadoDeVerificacao]
    @Query(sort: \Recorrente.nome) private var recorrentes: [Recorrente]

    private func estadoDe(_ verificacao: Verificacao) -> EstadoDaVerificacao {
        estados.first { $0.idDaVerificacao == verificacao.id }?.estado ?? .porVer
    }

    private var porVer: [Verificacao] { estado.verificacoes.filter { estadoDe($0) == .porVer } }

    private var esquecidas: [Recorrente] {
        recorrentes.filter {
            AnaliseDeRecorrentes.usoPorConfirmar(eSubscricao: $0.eSubscricao, ativa: $0.ativa, ultimaPergunta: $0.ultimaPerguntaDeUso, hoje: .now)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: "Recupera", aoVoltar: { dismiss() })
                resumo
                ForEach(estado.verificacoes) { verificacao in
                    CartaoDeVerificacao(verificacao: verificacao, estado: estadoDe(verificacao)) { novo in
                        marcar(verificacao, novo)
                    }
                }
                subscricoesEsquecidas
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .navigationTitle("Recupera")
        .toolbar(.hidden, for: .navigationBar)
        .animation(.snappy, value: estados.map(\.estadoRaw))
    }

    private func marcar(_ verificacao: Verificacao, _ novo: EstadoDaVerificacao) {
        if let existente = estados.first(where: { $0.idDaVerificacao == verificacao.id }) {
            existente.estado = novo
            existente.atualizadoEm = .now
        } else {
            contexto.insert(EstadoDeVerificacao(idDaVerificacao: verificacao.id, estado: novo))
        }
        try? contexto.save()
    }

    // MARK: - Resumo

    private var resumo: some View {
        let total = porVer.reduce(Decimal.zero) { $0 + ($1.valorPossivel?.maximo ?? 0) }
        return VStack(alignment: .leading, spacing: 8) {
            Legenda("Dinheiro à tua espera")
            Text(porVer.count == 1 ? "1 verificação por ver" : "\(porVer.count) verificações por ver")
                .font(Tema.fonte(22, .semibold))
                .foregroundStyle(Tema.tinta)
            if total > 0 {
                Text("até \(FormatadorDeMoeda.textoInteiroAgrupado(total)) € · estimativa")
                    .font(Tema.fonte(14, .medium))
                    .foregroundStyle(Tema.castanho)
            }
            Text("Cada uma leva poucos minutos. Marca o que já viste.")
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    // MARK: - Subscrições esquecidas

    @ViewBuilder
    private var subscricoesEsquecidas: some View {
        if !esquecidas.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Subscrições esquecidas")
                        .font(Tema.fonte(16, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("Ativas, e sem confirmares que ainda as usas há mais de 3 meses.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                }
                ForEach(esquecidas) { recorrente in
                    HStack {
                        Text(recorrente.nome)
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tinta)
                        Spacer()
                        Text("\(FormatadorDeMoeda.texto(recorrente.valor))/mês")
                            .font(Tema.fonte(14, .medium))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                NavigationLink {
                    RecorrentesView()
                } label: {
                    HStack(spacing: 4) {
                        Text("Abrir contas fixas")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .font(Tema.fonte(14, .medium))
                    .foregroundStyle(Tema.castanho)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao()
        }
    }
}

private struct CartaoDeVerificacao: View {
    let verificacao: Verificacao
    let estado: EstadoDaVerificacao
    let aoMudar: (EstadoDaVerificacao) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text(verificacao.titulo)
                    .font(Tema.fonte(16, .semibold))
                    .foregroundStyle(estado == .porVer ? Tema.tinta : Tema.tintaSuave)
                Spacer(minLength: 8)
                Menu {
                    ForEach([EstadoDaVerificacao.porVer, .feito, .naoSeAplica], id: \.self) { opcao in
                        Button {
                            aoMudar(opcao)
                        } label: {
                            if opcao == estado { Label(opcao.titulo, systemImage: "checkmark") } else { Text(opcao.titulo) }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(estado.titulo)
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold))
                    }
                    .font(Tema.fonte(12, .semibold))
                    .foregroundStyle(estado == .feito ? Tema.positivo : Tema.castanho)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Tema.bege, in: Capsule())
                }
            }
            if estado == .porVer {
                Text(verificacao.porque)
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
                if let valor = verificacao.valorPossivel {
                    EtiquetaDeEstimativa(valor)
                }
                if !verificacao.comoVerificar.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Legenda("Como verificar")
                        ForEach(Array(verificacao.comoVerificar.enumerated()), id: \.offset) { indice, passo in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(indice + 1).")
                                    .font(Tema.fonte(13, .semibold))
                                    .foregroundStyle(Tema.castanho)
                                Text(passo)
                                    .font(Tema.fonte(13))
                                    .foregroundStyle(Tema.tinta)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                RodapeDeFontes(fontes: verificacao.fontes, revistoEm: verificacao.revistoEm, aRever: verificacao.aRever(hoje: .now))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }
}

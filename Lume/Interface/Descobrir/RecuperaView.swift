import SwiftData
import SwiftUI

/// "Recupera": dinheiro que pode estar à tua espera — uma lista de
/// verificações para ir marcando, mais as subscrições esquecidas.
struct RecuperaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @Environment(EstadoDoDescobrir.self) private var estado
    @Query private var estados: [EstadoDeVerificacao]
    @Query(sort: \Recorrente.nome) private var recorrentes: [Recorrente]

    private func estadoDe(_ verificacao: Verificacao) -> EstadoDaVerificacao {
        estados.first { $0.idDaVerificacao == verificacao.id }?.estado ?? .porVer
    }

    private var porVer: [Verificacao] { estado.verificacoes.filter { estadoDe($0) == .porVer } }

    /// As por ver primeiro; as já vistas descem e recolhem-se.
    private var ordenadas: [Verificacao] {
        porVer + estado.verificacoes.filter { estadoDe($0) != .porVer }
    }

    private var esquecidas: [Recorrente] {
        recorrentes.filter {
            AnaliseDeRecorrentes.usoPorConfirmar(eSubscricao: $0.eSubscricao, ativa: $0.ativa, ultimaPergunta: $0.ultimaPerguntaDeUso, hoje: .now)
        }
    }

    var body: some View {
        EcraDoDescobrir(titulo: String(localized: "Recupera"), tema: .recupera, explicacao: BotaoDeExplicacao(titulo: "Recupera", introducao: "Dinheiro que pode estar à tua espera.", pontos: [
            PontoDeExplicacao("checklist", "Verificações", "Cada uma leva poucos minutos. Segue os passos e marca \"Já verifiquei\" ou \"Não se aplica\"."),
            PontoDeExplicacao("arrow.uturn.backward", "Desfazer", "As verificações vistas descem para o fim. Toca em \"Desfazer\" para voltar a abrir."),
            PontoDeExplicacao("repeat", "Subscrições esquecidas", "Subscrições ativas em que não confirmas há mais de 3 meses que ainda as usas."),
        ])) {
            resumo.entrada(0)
            if !ordenadas.isEmpty {
                SeccaoDoDescobrir(titulo: "Verificações") {
                    VStack(spacing: 12) {
                        ForEach(ordenadas) { verificacao in
                            CartaoDeVerificacao(verificacao: verificacao, estado: estadoDe(verificacao)) { novo in
                                marcar(verificacao, novo)
                            }
                        }
                    }
                }
                .entrada(1)
            }
            subscricoesEsquecidas.entrada(2)
        }
    }

    private func marcar(_ verificacao: Verificacao, _ novo: EstadoDaVerificacao) {
        // A verificação fecha-se e desce para o fim, com mola.
        withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) {
            gravar(verificacao, novo)
        }
    }

    private func gravar(_ verificacao: Verificacao, _ novo: EstadoDaVerificacao) {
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
        let vistas = estado.verificacoes.count - porVer.count
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Legenda("Dinheiro à tua espera")
                    if total > 0 {
                        Text("Pode haver até")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tintaSuave)
                            .padding(.top, 6)
                        ValorEmEuros(valor: total, tamanho: 40, emEuros: true)
                    }
                    Text(porVer.isEmpty ? String(localized: "Já viste tudo") : (porVer.count == 1 ? String(localized: "1 verificação por ver") : String(localized: "\(porVer.count) verificações por ver")))
                        .font(Tema.fonte(total > 0 ? 13 : 22, total > 0 ? .regular : .semibold))
                        .foregroundStyle(total > 0 ? Tema.tintaSuave : Tema.tinta)
                        .padding(.top, total > 0 ? 0 : 6)
                }
                Spacer(minLength: 0)
                Ilustracao(tipo: .carteira, escala: 0.56)
                    .padding(.trailing, -12)
            }
            if !estado.verificacoes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Verificações vistas")
                            .font(Tema.fonte(12, .medium))
                            .foregroundStyle(Tema.tinta)
                        Spacer(minLength: 8)
                        Text("\(vistas) de \(estado.verificacoes.count)")
                            .font(Tema.fonte(12, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.castanho)
                            .numeroAnimado(Double(vistas))
                    }
                    BarraDeProgresso(fracao: Double(vistas) / Double(estado.verificacoes.count), altura: 5, trilho: Tema.superficie.opacity(0.8))
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    // MARK: - Subscrições esquecidas

    @ViewBuilder
    private var subscricoesEsquecidas: some View {
        if !esquecidas.isEmpty {
            SeccaoDoDescobrir(titulo: "Subscrições esquecidas") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Sem uso confirmado há mais de 3 meses.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(esquecidas) { recorrente in
                    HStack(alignment: .firstTextBaseline) {
                        Text(recorrente.nome)
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tinta)
                            .lineLimit(2)
                        Spacer(minLength: 8)
                        Text("\(FormatadorDeMoeda.emEuros(recorrente.valor))/mês")
                            .font(Tema.fonte(14, .medium))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                NavigationLink {
                    RecorrentesView()
                } label: {
                    LigacaoComSeta(titulo: "Abrir contas fixas")
                }
                .buttonStyle(EscalaAoTocar())
                .padding(.bottom, -10)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao()
            }
        }
    }
}

private struct CartaoDeVerificacao: View {
    let verificacao: Verificacao
    let estado: EstadoDaVerificacao
    let aoMudar: (EstadoDaVerificacao) -> Void

    /// Os passos e as fontes ficam recolhidos: 11 cartões com tudo aberto
    /// eram uma parede de texto.
    @State private var comPassos = false

    var body: some View {
        Group {
            if estado == .porVer { aberto } else { fechado }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .transition(.cartao)
        .sensoryFeedback(.success, trigger: estado) { _, novo in novo == .feito }
    }

    /// Já vista: uma linha só, com o estado e "Desfazer".
    private var fechado: some View {
        HStack(spacing: 12) {
            Image(systemName: estado == .feito ? "checkmark.circle.fill" : "minus.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(estado == .feito ? Tema.castanho : Tema.tintaSuave)
                .symbolEffect(.bounce, value: estado)
            VStack(alignment: .leading, spacing: 2) {
                Text(verificacao.titulo)
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tintaSuave)
                Text(estado == .feito ? String(localized: "Verificado") : String(localized: "Não se aplica"))
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
            Spacer(minLength: 8)
            Button("Desfazer") { aoMudar(.porVer) }
                .font(Tema.fonte(13, .semibold))
                .foregroundStyle(Tema.castanho)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 6)
    }

    private var aberto: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(verificacao.titulo)
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(verificacao.porque)
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let valor = verificacao.valorPossivel {
                    EtiquetaDeEstimativa(valor)
                        .padding(.top, 2)
                }
            }
            if !verificacao.comoVerificar.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Button {
                        withAnimation(Tema.Movimento.mola) { comPassos.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(verificacao.comoVerificar.count == 1 ? String(localized: "Como verificar · 1 passo") : String(localized: "Como verificar · \(verificacao.comoVerificar.count) passos"))
                                .font(Tema.fonte(14, .semibold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .rotationEffect(.degrees(comPassos ? 180 : 0))
                        }
                        .foregroundStyle(Tema.castanho)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, -10)
                    .accessibilityValue(comPassos ? String(localized: "Aberto") : String(localized: "Fechado"))
                    if comPassos {
                        PassosLigados(passos: verificacao.comoVerificar, tamanho: 13)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            if comPassos || verificacao.comoVerificar.isEmpty {
                RodapeDeFontes(fontes: verificacao.fontes, revistoEm: verificacao.revistoEm, aRever: verificacao.aRever(hoje: .now))
            }
            HStack(spacing: 10) {
                BotaoLume(titulo: "Já verifiquei", simbolo: "checkmark", estilo: .secundario) { aoMudar(.feito) }
                Button("Não se aplica") { aoMudar(.naoSeAplica) }
                    .font(Tema.fonte(14, .semibold))
                    .foregroundStyle(Tema.tintaSuave)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
            }
        }
        .padding(20)
    }
}

import StoreKit
import SwiftData
import SwiftUI
import UIKit

// Os cartões que a Lumi mostra nas respostas. Os números vêm sempre do
// motor (Swift); aqui só se desenham e se ligam os botões às ações.

// MARK: - Onde gasto mais

struct CartaoDeGastosDaLumi: View {
    let resumo: AnaliseDaLumi.ResumoDeGastos
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]

    private var maior: Decimal { resumo.categorias.map(\.valor).max() ?? 1 }
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    /// As barras crescem do zero quando o cartão aparece: lê-se a
    /// proporção a formar-se, em vez de um bloco estático.
    @State private var barrasCheias = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Legenda(MotorDaLumi.nomeDoMes(ano: resumo.ano, mes: resumo.mes).uppercased())
                    Text(FormatadorDeMoeda.texto(resumo.total))
                        .font(Tema.fonte(28, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                }
                Spacer()
                if resumo.totalAnterior > .zero {
                    Variacao(atual: resumo.total, anterior: resumo.totalAnterior)
                }
            }

            VStack(spacing: 14) {
                ForEach(resumo.categorias, id: \.nome) { linha in
                    HStack(spacing: 12) {
                        IconeDeCategoria(categoria: categorias.first { $0.nome == linha.nome }, textoAlternativo: linha.nome, lado: 34)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(linha.nome.traduzido)
                                    .font(Tema.fonte(14, .medium))
                                    .foregroundStyle(Tema.tinta)
                                Spacer()
                                Text(FormatadorDeMoeda.texto(linha.valor))
                                    .font(Tema.fonte(14, .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Tema.tinta)
                            }
                            GeometryReader { geo in
                                Capsule().fill(Tema.bege)
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(Tema.douradoDaBarra)
                                            .frame(width: max(6, geo.size.width * fracao(linha.valor) * (barrasCheias || reduzirMovimento ? 1 : 0)))
                                    }
                            }
                            .frame(height: 6)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(linha.nome.traduzido): \(FormatadorDeMoeda.texto(linha.valor))")
                }
            }

            if !resumo.lojas.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Legenda(String(localized: "ONDE MAIS"))
                    ForEach(resumo.lojas.prefix(3), id: \.nome) { loja in
                        HStack {
                            Text(loja.nome)
                                .font(Tema.fonte(13))
                                .foregroundStyle(Tema.tintaSuave)
                            Spacer()
                            Text(FormatadorDeMoeda.texto(loja.valor))
                                .font(Tema.fonte(13, .medium))
                                .monospacedDigit()
                                .foregroundStyle(Tema.tinta)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .onAppear {
            guard !barrasCheias, !reduzirMovimento else { return }
            withAnimation(Tema.Movimento.mola.delay(0.12)) { barrasCheias = true }
        }
    }

    private func fracao(_ valor: Decimal) -> CGFloat {
        guard maior > .zero else { return 0 }
        return CGFloat((valor / maior as NSDecimalNumber).doubleValue)
    }
}

/// "▲ 15,50 €" face ao mês anterior. Gastar mais não é vermelho — é castanho;
/// a Lume não ralha.
private struct Variacao: View {
    let atual: Decimal
    let anterior: Decimal

    var body: some View {
        let diferenca = atual - anterior
        HStack(spacing: 4) {
            Image(systemName: diferenca > .zero ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: 11, weight: .bold))
            Text(FormatadorDeMoeda.texto(abs(diferenca)))
                .font(Tema.fonte(12, .semibold))
                .monospacedDigit()
        }
        .foregroundStyle(Tema.castanho)
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Tema.cafe, in: Capsule())
        .accessibilityLabel(diferenca > .zero
            ? String(localized: "Mais \(FormatadorDeMoeda.texto(diferenca)) do que no mês anterior")
            : String(localized: "Menos \(FormatadorDeMoeda.texto(abs(diferenca))) do que no mês anterior"))
    }
}

// MARK: - Onde posso poupar

struct CartaoDePoupancasDaLumi: View {
    let sinais: [AnaliseDaLumi.SinalDePoupanca]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(sinais.enumerated()), id: \.offset) { indice, sinal in
                if indice > 0 { Divider().overlay(Tema.separador).padding(.leading, 50) }
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: simbolo(sinal))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Tema.castanho)
                        .frame(width: 36, height: 36)
                        .background(Tema.cafe, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(titulo(sinal))
                            .font(Tema.fonte(14, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(detalhe(sinal))
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(FormatadorDeMoeda.texto(sinal.porAno))
                            .font(Tema.fonte(14, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tinta)
                        Text("por ano")
                            .font(Tema.fonte(11))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                .padding(.vertical, 14)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }

    private func simbolo(_ sinal: AnaliseDaLumi.SinalDePoupanca) -> String {
        switch sinal {
        case .acimaDoLimite: "exclamationmark.circle"
        case .subiu: "arrow.up.right"
        case .pequenasCompras: "cup.and.saucer"
        case .subscricao: "repeat"
        }
    }

    private func titulo(_ sinal: AnaliseDaLumi.SinalDePoupanca) -> String {
        switch sinal {
        case .acimaDoLimite(let categoria, let excesso):
            String(localized: "\(categoria.traduzido) passou o limite em \(FormatadorDeMoeda.texto(excesso))")
        case .subiu(let categoria, _, _):
            String(localized: "\(categoria.traduzido) está a subir")
        case .pequenasCompras(let nome, let vezes, _):
            String(localized: "\(vezes) compras pequenas em \(nome)")
        case .subscricao(let nome, _):
            String(localized: "Rever a subscrição \(nome)")
        }
    }

    private func detalhe(_ sinal: AnaliseDaLumi.SinalDePoupanca) -> String {
        switch sinal {
        case .acimaDoLimite:
            String(localized: "Se abrandares até ao fim do mês, não passa para o próximo.")
        case .subiu(_, let atual, let media):
            String(localized: "\(FormatadorDeMoeda.texto(atual)) este mês, contra \(FormatadorDeMoeda.texto(media)) de média.")
        case .pequenasCompras(_, _, let total):
            String(localized: "Somadas, já vão em \(FormatadorDeMoeda.texto(total)) este mês.")
        case .subscricao:
            String(localized: "Pergunta-me «que subscrições não valem a pena?» para veres porquê.")
        }
    }
}

// MARK: - Subscrições

struct CartaoDeSubscricaoDaLumi: View {
    let veredicto: AnaliseDaLumi.VeredictoDeSubscricao
    let estado: EstadoDoCartao
    let aoCancelar: () -> Void
    let aoManter: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(veredicto.nome)
                        .font(Tema.fonte(17, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text("\(FormatadorDeMoeda.texto(veredicto.porMes)) por mês")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(FormatadorDeMoeda.texto(veredicto.porAno))
                        .font(Tema.fonte(17, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                    Text("por ano")
                        .font(Tema.fonte(11))
                        .foregroundStyle(Tema.tintaSuave)
                }
            }

            if veredicto.rever {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(veredicto.motivos.enumerated()), id: \.offset) { _, motivo in
                        Label(Self.texto(motivo), systemImage: "circle.fill")
                            .labelStyle(PontoAntes())
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tinta)
                    }
                }
            } else {
                Label("Parece em ordem", systemImage: "checkmark.circle")
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(Tema.castanho)
            }

            Group {
                switch estado {
                case .proposta:
                    // "Quero cancelar", não só "Cancelar": ao lado de
                    // "Manter", "Cancelar" lia-se como fechar o cartão.
                    HStack(spacing: 10) {
                        BotaoLume(titulo: String(localized: "Quero cancelar"), simbolo: "xmark.circle", estilo: .secundario, acao: aoCancelar)
                        BotaoLume(titulo: String(localized: "Manter"), estilo: .secundario, acao: aoManter)
                    }
                case .feito:
                    EstadoFinal(texto: String(localized: "A preparar o cancelamento"), simbolo: "arrow.turn.down.right")
                case .recusado:
                    EstadoFinal(texto: String(localized: "Fica. Volto a perguntar daqui a 3 meses."), simbolo: "checkmark")
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .animation(Tema.Movimento.mola, value: estado)
    }

    static func texto(_ motivo: AnaliseDaLumi.MotivoDeRevisao) -> String {
        switch motivo {
        case .subiuPreco(let de, let para):
            String(localized: "Subiu de \(FormatadorDeMoeda.texto(de)) para \(FormatadorDeMoeda.texto(para)).")
        case .fidelizacaoAcaba(let data):
            String(localized: "A fidelização acaba a \(data.formatted(.dateTime.day().month(.wide))): boa altura para sair ou negociar.")
        case .semConfirmarUso:
            String(localized: "Há mais de 3 meses que não confirmas que a usas.")
        case .repetida(let outra):
            String(localized: "Tens também a \(outra), que faz o mesmo.")
        }
    }
}

private struct PontoAntes: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(Tema.dourado).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
            configuration.title.fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// O fim de um cartão: o que ficou feito, com o ícone a dar um salto ao
/// chegar para confirmar a ação.
private struct EstadoFinal: View {
    let texto: String
    let simbolo: String
    @State private var chegou = false

    var body: some View {
        Label {
            Text(texto)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: simbolo)
                .symbolEffect(.bounce, value: chegou)
        }
        .font(Tema.fonte(13, .semibold))
        .foregroundStyle(Tema.castanho)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tema.cafe, in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
        .onAppear { chegou = true }
    }
}

// MARK: - Cancelar

struct CartaoDeCancelarDaLumi: View {
    let nome: String
    let porAno: Decimal
    let pagina: URL?
    let texto: String
    let estado: EstadoDoCartao
    let aoJaCancelar: () -> Void
    let aoManter: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var assinaturasDaApple = false
    @State private var copiado = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: "Cancelar \(nome)"))
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
                Spacer()
                Text("\(FormatadorDeMoeda.texto(porAno))/ano")
                    .font(Tema.fonte(13, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.castanho)
            }

            Group {
            switch estado {
            case .proposta:
                VStack(spacing: 0) {
                    if let pagina {
                        linha(String(localized: "Abrir a página da \(nome)"), simbolo: "safari") { openURL(pagina) }
                        Divider().overlay(Tema.separador)
                    }
                    linha(String(localized: "Paga pela App Store? Abrir as assinaturas"), simbolo: "apple.logo") { assinaturasDaApple = true }
                    Divider().overlay(Tema.separador)
                    linha(copiado ? String(localized: "Pedido copiado") : String(localized: "Copiar o pedido de cancelamento"),
                          simbolo: copiado ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.string = texto
                        withAnimation(Tema.Movimento.rapido) { copiado = true }
                        // Volta ao normal, para se poder copiar outra vez.
                        Task {
                            try? await Task.sleep(for: .seconds(2.5))
                            withAnimation(Tema.Movimento.rapido) { copiado = false }
                        }
                    }
                    Divider().overlay(Tema.separador)
                    ShareLink(item: texto) {
                        LinhaDeAcao(titulo: String(localized: "Enviar o pedido por email ou mensagem"), simbolo: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .background(Tema.fundo, in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))

                Text("Quando o serviço confirmar, marca aqui para deixar de contar no teu mês.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    BotaoLume(titulo: String(localized: "Já cancelei"), simbolo: "checkmark", acao: aoJaCancelar)
                    BotaoLume(titulo: String(localized: "Afinal, manter"), estilo: .texto, acao: aoManter)
                        .fixedSize()
                }
            case .feito:
                EstadoFinal(texto: String(localized: "Cancelada na Lume"), simbolo: "checkmark.seal")
            case .recusado:
                EstadoFinal(texto: String(localized: "Mantida"), simbolo: "checkmark")
            }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .animation(Tema.Movimento.mola, value: estado)
        .manageSubscriptionsSheet(isPresented: $assinaturasDaApple)
        .sensoryFeedback(.success, trigger: copiado) { _, novo in novo }
    }

    private func linha(_ titulo: String, simbolo: String, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            LinhaDeAcao(titulo: titulo, simbolo: simbolo)
        }
        .buttonStyle(.plain)
    }
}

private struct LinhaDeAcao: View {
    let titulo: String
    let simbolo: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: simbolo)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tema.castanho)
                .frame(width: 22)
                .contentTransition(.symbolEffect(.replace))
            Text(titulo)
                .font(Tema.fonte(14, .medium))
                .foregroundStyle(Tema.tinta)
                .multilineTextAlignment(.leading)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(.vertical, 13)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

// MARK: - Repartir

struct CartaoDeRepartirDaLumi: View {
    let valor: Decimal
    let partes: [RepartidorDeExtra.Parte]
    let estado: EstadoDoCartao
    let aoAplicar: () -> Void
    let aoAjustar: () -> Void
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Repartir \(FormatadorDeMoeda.texto(valor))")
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
                Spacer()
                Text("só este mês")
                    .font(Tema.fonte(12, .medium))
                    .foregroundStyle(Tema.castanho)
            }

            VStack(spacing: 14) {
                ForEach(Array(partes.enumerated()), id: \.offset) { _, parte in
                    HStack(spacing: 12) {
                        icone(parte.destino)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Self.nome(parte.destino))
                                .font(Tema.fonte(14, .semibold))
                                .foregroundStyle(Tema.tinta)
                            Text(Self.motivo(parte.motivo))
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Text("+\(FormatadorDeMoeda.texto(parte.valor))")
                            .font(Tema.fonte(15, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tinta)
                            .numeroAnimado(parte.valor)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Group {
                switch estado {
                case .proposta:
                    HStack(spacing: 10) {
                        BotaoLume(titulo: String(localized: "Aplicar"), simbolo: "checkmark", acao: aoAplicar)
                        BotaoLume(titulo: String(localized: "Ajustar"), simbolo: "slider.horizontal.3", estilo: .secundario, acao: aoAjustar)
                    }
                case .feito:
                    EstadoFinal(texto: String(localized: "Aplicado aos limites deste mês"), simbolo: "checkmark.seal")
                case .recusado:
                    EstadoFinal(texto: String(localized: "Proposta fora de prazo"), simbolo: "clock.arrow.circlepath")
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        .animation(Tema.Movimento.mola, value: partes)
        .animation(Tema.Movimento.mola, value: estado)
    }

    @ViewBuilder
    private func icone(_ destino: RepartidorDeExtra.Destino) -> some View {
        switch destino {
        case .categoria(let nome):
            IconeDeCategoria(categoria: categorias.first { $0.nome == nome }, textoAlternativo: nome, lado: 34)
        case .meta:
            IconeDourado(simbolo: "target", lado: 34)
        case .folga:
            IconeDourado(simbolo: "sparkles", lado: 34)
        }
    }

    static func nome(_ destino: RepartidorDeExtra.Destino) -> String {
        switch destino {
        case .categoria(let nome): nome.traduzido
        case .meta(_, let nome): nome
        case .folga: String(localized: "Livre para o mês")
        }
    }

    static func motivo(_ motivo: RepartidorDeExtra.Motivo) -> String {
        switch motivo {
        case .tapaExcesso(let excesso): String(localized: "Tapa os \(FormatadorDeMoeda.texto(excesso)) que passaram do limite.")
        case .quaseNoLimite: String(localized: "Estava quase no limite.")
        case .metaComPrazo(let porMes): String(localized: "Para chegares a tempo faltam \(FormatadorDeMoeda.texto(porMes)) por mês.")
        case .proporcao: String(localized: "Na proporção do teu plano do mês.")
        case .folga: String(localized: "Fica disponível para gastar.")
        }
    }
}

/// "Ajustar": mexer euro a euro em cada parte; o que se tira vai para
/// "Livre para o mês" e o que se põe sai de lá — o total nunca muda.
struct AjustarReparticaoView: View {
    let valor: Decimal
    let aoGuardar: ([RepartidorDeExtra.Parte]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var partes: [RepartidorDeExtra.Parte]

    init(valor: Decimal, partes: [RepartidorDeExtra.Parte], aoGuardar: @escaping ([RepartidorDeExtra.Parte]) -> Void) {
        self.valor = valor
        self.aoGuardar = aoGuardar
        var todas = partes
        if !todas.contains(where: { $0.destino == .folga }) {
            todas.append(.init(destino: .folga, valor: .zero, motivo: .folga))
        }
        _partes = State(initialValue: todas)
    }

    private var indiceDaFolga: Int { partes.firstIndex { $0.destino == .folga } ?? 0 }

    var body: some View {
        VStack(spacing: 0) {
            BarraDeEdicao(titulo: String(localized: "Ajustar"), aoCancelar: { dismiss() }) {
                aoGuardar(partes.filter { $0.valor > .zero })
                dismiss()
            }
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(partes.indices, id: \.self) { i in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(CartaoDeRepartirDaLumi.nome(partes[i].destino))
                                    .font(Tema.fonte(15, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                Text(FormatadorDeMoeda.texto(partes[i].valor))
                                    .font(Tema.fonte(14))
                                    .monospacedDigit()
                                    .foregroundStyle(Tema.tintaSuave)
                                    .numeroAnimado(partes[i].valor)
                            }
                            Spacer()
                            if i != indiceDaFolga {
                                BotaoRedondo(simbolo: "minus", rotulo: String(localized: "Menos 1 €")) { mover(i, -1) }
                                    .disabled(partes[i].valor <= .zero)
                                BotaoRedondo(simbolo: "plus", rotulo: String(localized: "Mais 1 €")) { mover(i, 1) }
                                    .disabled(partes[indiceDaFolga].valor <= .zero)
                            }
                        }
                        .padding(18)
                        .cartao()
                    }
                    Text("O total fica sempre em \(FormatadorDeMoeda.texto(valor)): o que tiras vai para «Livre para o mês».")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .padding(.top, 4)
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.vertical, 16)
            }
        }
        .background(Tema.fundo)
        .sensoryFeedback(.selection, trigger: partes)
    }

    private func mover(_ i: Int, _ sentido: Int) {
        let folga = indiceDaFolga
        let passo = sentido > 0 ? min(1, partes[folga].valor) : min(1, partes[i].valor)
        guard passo > .zero else { return }
        withAnimation(.snappy) {
            partes[i].valor += sentido > 0 ? passo : -passo
            partes[folga].valor += sentido > 0 ? -passo : passo
        }
    }
}

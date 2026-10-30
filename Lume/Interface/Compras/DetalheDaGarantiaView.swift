import SwiftData
import SwiftUI

/// Os detalhes de uma garantia: até quando vale, o que fazer se for preciso
/// acioná-la, e o talão (se houver), com zoom para ler os valores pequenos.
struct DetalheDaGarantiaView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    let garantia: Garantia
    @State private var eliminar = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(
                    legenda: garantia.loja ?? String(localized: "Garantia"),
                    titulo: garantia.produto,
                    aoVoltar: { dismiss() },
                    simboloDeVoltar: "xmark"
                ) {
                    BotaoDeExplicacao(titulo: "Garantia", pontos: [
                        PontoDeExplicacao("phone", "Acionar a garantia", "Contacta a loja ou o fabricante o quanto antes, com o talão e a descrição do problema."),
                        PontoDeExplicacao("checkmark.shield", "Os teus direitos", "Em Portugal tens direito a reparação, substituição, redução do preço ou devolução do dinheiro."),
                        PontoDeExplicacao("hand.pinch", "Ler o talão", "Afasta dois dedos para ampliar; toque duplo repõe."),
                    ])
                }

                resumo.entrada(0)

                if garantia.expirada {
                    aviso(
                        titulo: String(localized: "Garantia expirada"),
                        texto: String(localized: "Já não é possível acionar esta garantia pela via normal."),
                        cor: Tema.negativo,
                        fundo: Tema.fundoNegativo
                    )
                } else if Garantias.aAproximarSeDoFim(dataFim: garantia.dataFim) {
                    aviso(
                        titulo: String(localized: "Preciso de acionar?"),
                        texto: String(localized: "Contacta a loja o quanto antes, com o talão."),
                        cor: Tema.aviso,
                        fundo: Tema.fundoDoAviso
                    )
                }

                if let prazo = garantia.prazoDeDevolucao {
                    linhaDeData(String(localized: "Prazo de devolução da loja"), prazo)
                }

                if let fotoDoTalao = garantia.fotoDoTalao, let imagem = UIImage(data: fotoDoTalao) {
                    VStack(alignment: .leading, spacing: 8) {
                        Legenda("Talão")
                            .padding(.leading, 4)
                        VisualizadorComZoom(imagem: imagem)
                    }
                    .entrada(2)
                }

                NotaDeRodape("Estimativa pela duração legal mínima (\(RegrasDeGarantia.atuais.duracaoLegalEmMeses) meses), revista em \(RegrasDeGarantia.atuais.revistoEm). Confirma na loja; não é aconselhamento legal.")
                    .padding(.horizontal, 4)

                // A ação destrutiva fica no fim, separada do resto.
                BotaoLume(titulo: "Eliminar garantia", simbolo: "trash", estilo: .destrutivo) { eliminar = true }
                    .padding(.top, 8)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .confirmationDialog(
            "Eliminar esta garantia?",
            isPresented: $eliminar,
            titleVisibility: .visible
        ) {
            Button("Eliminar", role: .destructive) {
                contexto.delete(garantia)
                try? contexto.save()
                dismiss()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Deixas de receber avisos antes do fim da garantia.")
        }
    }

    private var resumo: some View {
        VStack(spacing: 0) {
            linhaDoResumo(String(localized: "Valor"), FormatadorDeMoeda.texto(garantia.valor))
            Divider().overlay(Tema.separador)
            linhaDoResumo(String(localized: "Comprado a"), garantia.dataDaCompra.formatted(.dateTime.day().month(.wide).year().locale(FormatadorDeMoeda.localidade)))
            Divider().overlay(Tema.separador)
            HStack {
                Text("Garantia até")
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
                Spacer()
                SeloDeGarantia(dataFim: garantia.dataFim)
            }
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 18)
        .cartao()
    }

    private func linhaDoResumo(_ rotulo: String, _ valor: String) -> some View {
        HStack {
            Text(rotulo)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tintaSuave)
            Spacer()
            Text(valor)
                .font(Tema.fonte(14, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func linhaDeData(_ rotulo: String, _ data: Date) -> some View {
        HStack {
            Text(rotulo)
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
            Spacer()
            Text(data.formatted(.dateTime.day().month(.wide).year().locale(FormatadorDeMoeda.localidade)))
                .font(Tema.fonte(13, .semibold))
                .foregroundStyle(Tema.tinta)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .cartao()
        .accessibilityElement(children: .combine)
        .entrada(1)
    }

    private func aviso(titulo: String, texto: String, cor: Color, fundo: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titulo)
                .font(Tema.fonte(14, .semibold))
                .foregroundStyle(cor)
            Text(texto)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tinta)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao(fundo)
        .accessibilityElement(children: .combine)
        .entrada(1)
    }
}

/// A fotografia do talão, com zoom (pinça) e arrasto — para ler valores
/// pequenos sem sair do ecrã.
private struct VisualizadorComZoom: View {
    let imagem: UIImage
    @State private var escala: CGFloat = 1
    @State private var escalaAnterior: CGFloat = 1
    @State private var deslocamento: CGSize = .zero
    @State private var deslocamentoAnterior: CGSize = .zero

    var body: some View {
        Image(uiImage: imagem)
            .resizable()
            .scaledToFit()
            .scaleEffect(escala)
            .offset(deslocamento)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
            .contentShape(Rectangle())
            .gesture(
                MagnifyGesture()
                    .onChanged { valor in
                        escala = max(1, min(escalaAnterior * valor.magnification, 4))
                    }
                    .onEnded { _ in
                        escalaAnterior = escala
                        if escala == 1 { deslocamento = .zero; deslocamentoAnterior = .zero }
                    }
            )
            .simultaneousGesture(
                DragGesture()
                    .onChanged { valor in
                        guard escala > 1 else { return }
                        deslocamento = CGSize(
                            width: deslocamentoAnterior.width + valor.translation.width,
                            height: deslocamentoAnterior.height + valor.translation.height
                        )
                    }
                    .onEnded { _ in deslocamentoAnterior = deslocamento }
            )
            .onTapGesture(count: 2) {
                withAnimation(.snappy(duration: 0.2)) {
                    escala = 1
                    escalaAnterior = 1
                    deslocamento = .zero
                    deslocamentoAnterior = .zero
                }
            }
            .accessibilityLabel("Fotografia do talão")
            .accessibilityHint("Toque duplo para ampliar ou repor o zoom")
    }
}

#Preview {
    let garantia = Garantia(produto: "Máquina de café", loja: "Worten", dataDaCompra: .now, valor: 349, duracaoEmMeses: 24)
    return DetalheDaGarantiaView(garantia: garantia)
        .modelContainer(ContentorDeDados.emMemoria())
}

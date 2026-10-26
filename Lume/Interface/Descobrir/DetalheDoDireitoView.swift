import SwiftUI

/// Um direito por inteiro: o que é, porque te aparece, quanto pode valer,
/// como pedir — e de onde vem a informação.
struct DetalheDoDireitoView: View {
    let resultado: ResultadoDeDireito

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(EstadoDoDescobrir.self) private var estado

    private var direito: Direito { resultado.direito }

    private var porqueAparece: [LinhaDeResposta] {
        guard let pacote = estado.pacote else { return [] }
        return LeituraDeRespostas.porqueAparece(direito, pacote: pacote, respostas: estado.respostas, calendario: .current)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: direito.tema.titulo, titulo: direito.titulo, aoVoltar: { dismiss() }) {
                    IconeDeTema(tema: direito.tema, lado: 48)
                }

                destaque

                if !porqueAparece.isEmpty {
                    CartaoDeSeccao(titulo: "Porque aparece", simbolo: "person.text.rectangle") {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(porqueAparece.enumerated()), id: \.offset) { indice, linha in
                                if indice > 0 { Divisoria(recuo: 0).padding(.vertical, 12) }
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text(linha.pergunta)
                                        .font(Tema.fonte(13))
                                        .foregroundStyle(Tema.tintaSuave)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 12)
                                    Text(linha.resposta)
                                        .font(Tema.fonte(14, .semibold))
                                        .foregroundStyle(Tema.tinta)
                                        .multilineTextAlignment(.trailing)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }

                if !direito.passos.isEmpty {
                    CartaoDeSeccao(titulo: "Como pedir", simbolo: "list.number") {
                        PassosLigados(passos: direito.passos)
                        if let fonte = direito.fontes.first {
                            BotaoLume(titulo: "Abrir site oficial", simbolo: "arrow.up.right") {
                                openURL(fonte.url)
                            }
                            .padding(.top, 4)
                        }
                    }
                } else if let fonte = direito.fontes.first {
                    BotaoLume(titulo: "Abrir site oficial", simbolo: "arrow.up.right") {
                        openURL(fonte.url)
                    }
                }

                if !direito.documentos.isEmpty {
                    CartaoDeSeccao(titulo: "Documentos", simbolo: "doc.on.doc") {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(direito.documentos.enumerated()), id: \.offset) { _, documento in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Image(systemName: "doc.text")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Tema.castanho)
                                        .frame(width: 18)
                                    Text(documento)
                                        .font(Tema.fonte(14))
                                        .foregroundStyle(Tema.tinta)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }

                if let prazo = direito.prazo {
                    CartaoDeSeccao(titulo: "Prazo", simbolo: "calendar") {
                        Text(prazo)
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tinta)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                RodapeDeFontes(fontes: direito.fontes, revistoEm: direito.revistoEm, aRever: resultado.aRever)
                    .padding(.horizontal, 4)
                AvisoInformativo()
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .navigationTitle(direito.titulo)
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Destaque

    /// O que falta (Quase) ou quando passa a valer (Mais tarde).
    private var notaDoDestaque: (texto: String, simbolo: String)? {
        if let passo = resultado.passoEmFalta { return (String(localized: "Falta: \(passo)"), "arrow.turn.down.right") }
        if SituacaoDoDireito(resultado, em: estado.resultado) == .futuro, let texto = direito.futuroTexto {
            return (texto, "hourglass")
        }
        return nil
    }

    /// A situação, o valor possível e o resumo, num cartão de destaque.
    private var destaque: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let situacao = SituacaoDoDireito(resultado, em: estado.resultado) {
                CapsulaDeSituacao(situacao: situacao)
            }
            if let estimativa = direito.estimativa {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("até")
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tintaSuave)
                        Text("\(FormatadorDeMoeda.textoInteiroAgrupado(estimativa.maximo))")
                            .font(Tema.fonte(40, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Tema.tinta)
                        Text("€\(EtiquetaDeEstimativa.sufixo(estimativa))")
                            .font(Tema.fonte(18, .medium))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    Text("Estimativa — o valor certo depende do teu caso.")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
                .accessibilityElement(children: .combine)
            }
            Text(direito.resumo)
                .font(Tema.fonte(15))
                .foregroundStyle(Tema.tinta)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            if let nota = notaDoDestaque {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: nota.simbolo)
                        .font(.system(size: 12, weight: .semibold))
                    Text(nota.texto)
                        .font(Tema.fonte(13, .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Tema.castanho)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tema.superficie.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }
}

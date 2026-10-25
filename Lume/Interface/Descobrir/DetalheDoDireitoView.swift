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
                CabecalhoDeEcra(legenda: direito.tema.titulo, titulo: direito.titulo, aoVoltar: { dismiss() })

                VStack(alignment: .leading, spacing: 12) {
                    Text(direito.resumo)
                        .font(Tema.fonte(15))
                        .foregroundStyle(Tema.tinta)
                        .fixedSize(horizontal: false, vertical: true)
                    if let estimativa = direito.estimativa {
                        EtiquetaDeEstimativa(estimativa)
                    }
                    if let passo = resultado.passoEmFalta {
                        Label("Falta: \(passo)", systemImage: "exclamationmark.circle")
                            .font(Tema.fonte(13, .medium))
                            .foregroundStyle(Tema.aviso)
                    }
                }

                if !porqueAparece.isEmpty {
                    seccao("Porque aparece") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(porqueAparece, id: \.self) { linha in
                                HStack(alignment: .firstTextBaseline) {
                                    Text(linha.pergunta)
                                        .foregroundStyle(Tema.tintaSuave)
                                    Spacer(minLength: 12)
                                    Text(linha.resposta)
                                        .foregroundStyle(Tema.tinta)
                                        .multilineTextAlignment(.trailing)
                                }
                                .font(Tema.fonte(14))
                            }
                        }
                    }
                }

                if !direito.passos.isEmpty {
                    seccao("Como pedir") { lista(direito.passos, numerada: true) }
                }
                if !direito.documentos.isEmpty {
                    seccao("Documentos") { lista(direito.documentos, numerada: false) }
                }
                if let prazo = direito.prazo {
                    seccao("Prazo") {
                        Text(prazo)
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let fonte = direito.fontes.first {
                    BotaoLume(titulo: "Abrir site oficial", simbolo: "arrow.up.right") {
                        openURL(fonte.url)
                    }
                }

                RodapeDeFontes(fontes: direito.fontes, revistoEm: direito.revistoEm, aRever: resultado.aRever)
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .navigationTitle(direito.titulo)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func seccao<Conteudo: View>(_ titulo: String, @ViewBuilder conteudo: () -> Conteudo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Legenda(titulo)
            conteudo()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }

    private func lista(_ itens: [String], numerada: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(itens.enumerated()), id: \.offset) { indice, texto in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(numerada ? "\(indice + 1)." : "•")
                        .font(Tema.fonte(14, .semibold))
                        .foregroundStyle(Tema.castanho)
                        .frame(minWidth: 16, alignment: .leading)
                    Text(texto)
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tinta)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

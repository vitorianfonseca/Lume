import SwiftUI

/// Revelação progressiva (revisão do texto, 30/10): os ecrãs mostram só o
/// essencial — um número, um título, uma linha curta. A explicação inteira
/// continua na app, mas vive aqui, atrás de um "ⓘ".
///
/// Regras:
/// - no ecrã, uma linha de apoio por bloco (até ~60 caracteres);
/// - "como funciona", gestos e pormenores → `BotaoDeExplicacao`;
/// - avisos legais e "confirma na fonte" → `NotaDeRodape`, no fim;
/// - confirmações destrutivas e erros ficam como estão.

/// Um ponto de uma explicação: um símbolo, um título curto e o texto.
struct PontoDeExplicacao: Identifiable {
    let id = UUID()
    let simbolo: String
    let titulo: LocalizedStringKey
    let texto: LocalizedStringKey

    init(_ simbolo: String, _ titulo: LocalizedStringKey, _ texto: LocalizedStringKey) {
        self.simbolo = simbolo
        self.titulo = titulo
        self.texto = texto
    }
}

/// O botão "ⓘ" que abre a folha de explicação. Mesmo tamanho dos
/// `BotaoRedondo` quando vai no cabeçalho; mais discreto ao lado de um título.
struct BotaoDeExplicacao: View {
    let titulo: LocalizedStringKey
    var introducao: LocalizedStringKey?
    let pontos: [PontoDeExplicacao]
    /// `true` no canto do cabeçalho; `false` ao lado de um título de secção.
    var redondo = true

    @State private var aberta = false

    var body: some View {
        Button { aberta = true } label: {
            Image(systemName: "info")
                .font(.system(size: redondo ? 15 : 12, weight: .semibold))
                .foregroundStyle(Tema.tinta)
                .frame(width: redondo ? BotaoRedondo.tamanho : 24, height: redondo ? BotaoRedondo.tamanho : 24)
                .background(Tema.bege, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .padding(redondo ? -2 : -10)
        }
        .buttonStyle(EscalaAoTocar())
        .accessibilityLabel(Text("Como funciona"))
        .sheet(isPresented: $aberta) {
            FolhaDeExplicacao(titulo: titulo, introducao: introducao, pontos: pontos)
        }
        .onAppear {
            // "-abrirExplicacao" abre a folha ao arrancar — só para capturas.
            #if DEBUG
            if CommandLine.arguments.contains("-abrirExplicacao") { aberta = true }
            #endif
        }
    }
}

/// A folha com a explicação inteira: título, uma introdução opcional e os
/// pontos, cada um com o seu símbolo dourado.
struct FolhaDeExplicacao: View {
    let titulo: LocalizedStringKey
    var introducao: LocalizedStringKey?
    let pontos: [PontoDeExplicacao]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    // O título na linha do "fechar": sem uma faixa vazia por cima.
                    HStack(alignment: .center) {
                        Text(titulo)
                            .font(Tema.fonte(24, .semibold))
                            .foregroundStyle(Tema.tinta)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 12)
                        BotaoRedondo(simbolo: "xmark", rotulo: "Fechar") { dismiss() }
                            .padding(.trailing, Tema.topoDaFolha - Tema.margemDoEcra)
                    }
                    if let introducao {
                        Text(introducao)
                            .font(Tema.fonte(15))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                VStack(alignment: .leading, spacing: 20) {
                    ForEach(pontos) { ponto in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: ponto.simbolo)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Tema.ouro)
                                .frame(width: 36, height: 36)
                                .background(Tema.bege, in: RoundedRectangle(cornerRadius: 10))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ponto.titulo)
                                    .font(Tema.fonte(15, .semibold))
                                    .foregroundStyle(Tema.tinta)
                                Text(ponto.texto)
                                    .font(Tema.fonte(14))
                                    .foregroundStyle(Tema.tintaSuave)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Tema.fundo)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// A nota pequena no fim de um ecrã: avisos legais, "confirma na fonte",
/// pormenores que não mudam o que a pessoa faz. Um só estilo em toda a app.
struct NotaDeRodape: View {
    let texto: Text
    var simbolo = "info.circle"

    init(_ chave: LocalizedStringKey, simbolo: String = "info.circle") {
        texto = Text(chave)
        self.simbolo = simbolo
    }

    init(verbatim: String, simbolo: String = "info.circle") {
        texto = Text(verbatim)
        self.simbolo = simbolo
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: simbolo)
                .font(.system(size: 11, weight: .medium))
                .padding(.top, 2)
                .accessibilityHidden(true)
            texto
                .font(Tema.fonte(12))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Tema.tintaSuave)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

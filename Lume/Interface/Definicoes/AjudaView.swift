import SwiftUI

/// "Ajuda e apoio": as perguntas que mais aparecem, cada uma a abrir no sítio.
struct AjudaView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var aberta: String?

    struct Pergunta: Identifiable {
        let pergunta: String
        let resposta: String
        var id: String { pergunta }
    }

    static let perguntas: [Pergunta] = [
        Pergunta(
            pergunta: String(localized: "Como abro a Lumi?"),
            resposta: String(localized: "Em qualquer ecrã, puxa para baixo a partir do topo, mais do que o normal. Sentes um toque quando começas e outro quando podes largar. Com o VoiceOver, usa a ação \"Falar com a Lumi\".")
        ),
        Pergunta(
            pergunta: String(localized: "Onde ficam os meus dados?"),
            resposta: String(localized: "No teu iPhone e no teu iCloud privado. A Lume não tem servidores: ninguém além de ti vê os teus movimentos.")
        ),
        Pergunta(
            pergunta: String(localized: "Como faço uma cópia de segurança?"),
            resposta: String(localized: "Em Perfil → Dados → Exportar cópia de segurança. Fica um ficheiro .lume que podes guardar onde quiseres e importar noutro iPhone.")
        ),
        Pergunta(
            pergunta: String(localized: "A Lume envia alguma coisa para a internet?"),
            resposta: String(localized: "Só se escolheres. A leitura de talões e frases é feita no iPhone. O Claude só é usado se puseres a tua chave em Perfil → Inteligência, e só quando tocas para o usar.")
        ),
        Pergunta(
            pergunta: String(localized: "O Descobrir é aconselhamento financeiro?"),
            resposta: String(localized: "Não. É informação a partir de fontes oficiais, com a data em que foi revista. Antes de decidir, confirma sempre no site oficial: cada regra tem a ligação.")
        ),
        Pergunta(
            pergunta: String(localized: "As minhas respostas do questionário saem do iPhone?"),
            resposta: String(localized: "Não. Ficam no teu perfil, no iPhone e no teu iCloud, e entram na cópia de segurança. Podes revê-las a qualquer momento em Descobrir → Apoios e direitos.")
        ),
        Pergunta(
            pergunta: String(localized: "Como protejo a app com Face ID?"),
            resposta: String(localized: "Em Perfil → Bloqueio. Escolhes também quanto tempo pode passar fora da app antes de pedir outra vez.")
        ),
        Pergunta(
            pergunta: String(localized: "O iCloud diz que não está a sincronizar."),
            resposta: String(localized: "Confirma que tens sessão iniciada no iCloud em Definições do iPhone e que o iCloud Drive está ligado. Os dados continuam guardados no iPhone e sincronizam quando o iCloud voltar.")
        ),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Perfil", titulo: "Ajuda e apoio", aoVoltar: { dismiss() })

                VStack(spacing: 0) {
                    ForEach(Array(Self.perguntas.enumerated()), id: \.element.id) { indice, item in
                        if indice > 0 {
                            Rectangle().fill(Tema.separador).frame(height: 0.5).padding(.leading, 18)
                        }
                        linha(item)
                    }
                }
                .padding(.vertical, 4)
                .cartao()
                .entrada(0)

                VStack(spacing: 0) {
                    if let email = LigacoesDaLume.escreverAoSuporte {
                        ligacao("Escrever ao suporte", simbolo: "envelope", url: email)
                        Rectangle().fill(Tema.separador).frame(height: 0.5).padding(.leading, 18)
                    }
                    ligacao("Política de privacidade", simbolo: "hand.raised", url: LigacoesDaLume.privacidade)
                    Rectangle().fill(Tema.separador).frame(height: 0.5).padding(.leading, 18)
                    ligacao("Termos de utilização", simbolo: "doc.text", url: LigacoesDaLume.termos)
                }
                .padding(.vertical, 4)
                .cartao()
                .entrada(1)

                NotaDeRodape(verbatim: String(localized: "Isto é informação, não aconselhamento financeiro.") + " · Lume \(LigacoesDaLume.versao)")
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .navigationTitle("Ajuda e apoio")
        .toolbar(.hidden, for: .navigationBar)
    }

    private func ligacao(_ titulo: LocalizedStringKey, simbolo: String, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: simbolo)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Tema.ouro)
                    .frame(width: 22)
                Text(titulo)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.tintaFosca)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func linha(_ item: Pergunta) -> some View {
        let aberto = aberta == item.id
        return Button {
            withAnimation(Tema.Movimento.mola) { aberta = aberto ? nil : item.id }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(item.pergunta)
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(aberto ? Tema.ouro : AnyShapeStyle(Tema.tintaFosca))
                        .rotationEffect(.degrees(aberto ? 180 : 0))
                }
                if aberto {
                    Text(item.resposta)
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tintaSuave)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.deslizarDeCima)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: aberto)
        .accessibilityAddTraits(aberto ? [.isSelected] : [])
        .accessibilityHint(aberto ? String(localized: "Toca para fechar") : String(localized: "Toca para ver a resposta"))
    }
}

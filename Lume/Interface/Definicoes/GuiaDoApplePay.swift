import SwiftData
import SwiftUI

/// Os passos para a Lume registar sozinha os pagamentos com Apple Pay. A
/// Apple não deixa uma app criar a automação: quem a cria é a pessoa, nos
/// Atalhos — por isso os passos são os do ecrã que ela vai ver, um a um.
/// Usado no Perfil → Registo automático, no fim das boas-vindas e no Resumo.
struct GuiaDoApplePay: View {
    @Environment(\.openURL) private var abrirURL
    @AppStorage("recebeuPagamentoApplePay") private var ativo = false
    /// Ao tocar em "Importar extrato" no rodapé.
    var aoImportarExtrato: (() -> Void)?

    private static let passos: [LocalizedStringKey] = [
        "Abre a app Atalhos, toca em **Automação** e depois em **+**.",
        "Escolhe **Transação**, marca os teus cartões e escolhe **Executar imediatamente**.",
        "Toca em **Seguinte** e em **Criar novo atalho**.",
        "Procura **Lume** e escolhe a ação **Registar pagamento**.",
        "Nos campos **Comerciante**, **Valor** e **Cartão** da ação, escolhe a **Entrada do atalho** correspondente.",
        "Paga uma coisa com Apple Pay. A Lume avisa quando ficar ativo.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
            estado

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.passos.enumerated()), id: \.offset) { indice, texto in
                    if indice > 0 { Divider().overlay(Tema.separador).padding(.leading, 40) }
                    PassoDoGuia(numero: indice + 1, texto: texto)
                }
            }
            .padding(.horizontal, 16)
            .cartao()

            BotaoLume(titulo: String(localized: "Abrir a app Atalhos"), simbolo: "arrow.up.right.square") {
                if let endereco = URL(string: "shortcuts://") { abrirURL(endereco) }
            }

            VStack(alignment: .leading, spacing: 10) {
                NotaDeRodape("O Apple Pay só vê o que pagas com ele. O cartão físico, as compras online e o MB Way entram pelos alertas do banco, em baixo, ou pelo extrato.")
                if let aoImportarExtrato {
                    BotaoLume(titulo: String(localized: "Importar extrato do banco"), simbolo: "square.and.arrow.down", estilo: .secundario, acao: aoImportarExtrato)
                }
            }
        }
    }

    private var estado: some View {
        HStack(spacing: 14) {
            Image(systemName: ativo ? "checkmark.seal.fill" : "wallet.pass.fill")
                .font(.system(size: 22, weight: .medium))
                .textoDourado()
                .frame(width: 44, height: 44)
                .background(Tema.superficie, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(ativo ? String(localized: "Ativo") : String(localized: "Ainda por configurar"))
                    .font(Tema.fonte(16, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(ativo
                     ? String(localized: "Os pagamentos com Apple Pay entram sozinhos, já com categoria.")
                     : String(localized: "Uns minutos, uma vez só. Depois cada pagamento com Apple Pay fica registado sem escreveres nada."))
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }
}

/// O segundo caminho: os alertas que o banco manda por SMS ou email a cada
/// movimento. Apanham o que o Apple Pay não vê, desde que o banco os envie.
struct GuiaDosAlertas: View {
    @Environment(\.openURL) private var abrirURL
    @AppStorage(RegistarAlertaIntent.chaveDoPrimeiro) private var ativo = false

    private static let passos: [LocalizedStringKey] = [
        "Na app do teu banco, liga os alertas de movimentos por **SMS** ou por **email**.",
        "Nos Atalhos, toca em **Automação**, em **+** e escolhe **Mensagem** (ou **Email**).",
        "Em **Remetente**, escolhe o do banco. Em **A mensagem contém**, escreve **EUR**. Escolhe **Executar imediatamente**.",
        "Toca em **Seguinte**, em **Criar novo atalho** e junta a ação **Registar alerta do banco** da Lume.",
        "No campo **Texto do alerta**, escolhe a **Entrada do atalho**.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                TituloDeSeccao(titulo: "Alertas do banco")
                Spacer()
                Text(ativo ? String(localized: "Ativo") : String(localized: "Por configurar"))
                    .font(Tema.fonte(13, .medium))
                    .foregroundStyle(ativo ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
            }
            Text("Para o cartão físico, as compras online e o MB Way. Os códigos e os avisos que não são movimentos ficam de fora.")
                .font(Tema.fonte(13))
                .foregroundStyle(Tema.tintaSuave)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.passos.enumerated()), id: \.offset) { indice, texto in
                    if indice > 0 { Divider().overlay(Tema.separador).padding(.leading, 40) }
                    PassoDoGuia(numero: indice + 1, texto: texto)
                }
            }
            .padding(.horizontal, 16)
            .cartao()

            BotaoLume(titulo: String(localized: "Abrir a app Atalhos"), simbolo: "arrow.up.right.square", estilo: .secundario) {
                if let endereco = URL(string: "shortcuts://") { abrirURL(endereco) }
            }
        }
    }
}

/// Um passo numerado dos guias de configuração.
private struct PassoDoGuia: View {
    let numero: Int
    let texto: LocalizedStringKey

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(numero)")
                .font(Tema.fonte(13, .bold))
                .foregroundStyle(Tema.ouro)
                .frame(width: 24, height: 24)
                .background(Tema.areia, in: Circle())
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 7 }
            Text(texto)
                .font(Tema.fonte(14))
                .foregroundStyle(Tema.tinta)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
    }
}

/// O guia numa folha, para abrir do Resumo e das boas-vindas.
struct GuiaDoApplePayFolha: View {
    @Environment(\.dismiss) private var dismiss
    @State private var importarExtrato = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
                CabecalhoDeEcra(legenda: "Apple Pay", titulo: "Registo automático", aoVoltar: { dismiss() }, simboloDeVoltar: "xmark")
                GuiaDoApplePay { importarExtrato = true }
                GuiaDosAlertas()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, Tema.Espaco.fundoDoEcra)
        }
        .background(Tema.fundo)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $importarExtrato) { ImportarExtratoView() }
    }
}

#Preview {
    GuiaDoApplePayFolha()
        .modelContainer(ContentorDeDados.emMemoria())
}

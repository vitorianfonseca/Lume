import SwiftUI

/// O detalhe de um movimento — o ecrã 11 do Figma: ícone da categoria ao
/// centro, valor em grande e as linhas Categoria/Conta/Data/Origem no mesmo
/// padrão do editor.
struct MovimentoView: View {
    let transacao: Transacao
    let aoEditar: () -> Void
    let aoFechar: () -> Void

    @State private var mostrarTalao = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Cabeçalho padrão dos ecrãs secundários, com fechar
                // (o detalhe abre numa folha).
                // A legenda diz o tipo; a data completa já está na linha Data.
                CabecalhoDeEcra(
                    legenda: transacao.tipo == .receita ? String(localized: "Receita") : String(localized: "Despesa"),
                    titulo: "Movimento",
                    aoVoltar: aoFechar,
                    simboloDeVoltar: "xmark"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 4)
                .entrada(0)

                // O cartão do movimento: o ícone 3D da categoria, o nome e o
                // valor com euros grandes e cêntimos pequenos.
                VStack(spacing: 12) {
                    IconeDeCategoria(categoria: transacao.categoria, textoAlternativo: titulo, lado: 54)
                    Text(titulo)
                        .font(Tema.fonte(22, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .multilineTextAlignment(.center)
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        if transacao.tipo == .receita {
                            Text("+")
                                .font(Tema.fonte(39, .medium))
                                .foregroundStyle(Tema.positivo)
                        }
                        ValorEmEuros(
                            valor: transacao.tipo == .receita ? transacao.valor : -transacao.valor,
                            tamanho: 39,
                            peso: .medium,
                            cor: transacao.tipo == .receita ? Tema.positivo : Tema.tinta
                        )
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(valorFormatado)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .cartao()
                .entrada(1)

                // O mesmo padrão de linha do editor, aqui só de leitura.
                VStack(alignment: .leading, spacing: 0) {
                    LinhaDeFormulario(rotulo: "Categoria", simbolo: "square.grid.2x2", mostrarChevron: false) {
                        Text(transacao.categoria?.nome.traduzido ?? String(localized: "Sem categoria"))
                            .foregroundStyle(transacao.categoria == nil ? Tema.tintaSuave : Tema.tinta)
                    }
                    divisor
                    LinhaDeFormulario(rotulo: "Conta", simbolo: "creditcard", mostrarChevron: false) {
                        Text(nomeDaConta)
                    }
                    divisor
                    LinhaDeFormulario(rotulo: "Data", simbolo: "calendar", mostrarChevron: false) {
                        Text(dataCompleta)
                            .monospacedDigit()
                    }
                    divisor
                    LinhaDeFormulario(rotulo: "Registado por", simbolo: simboloDaOrigem, mostrarChevron: false) {
                        Text(transacao.origem.nome ?? String(localized: "Manual"))
                    }
                    if let nota = transacao.nota, !nota.isEmpty {
                        divisor
                        VStack(alignment: .leading, spacing: 6) {
                            Legenda("Nota")
                            Text(nota)
                                .font(Tema.fonte(14))
                                .foregroundStyle(Tema.tinta)
                        }
                        .padding(.vertical, 14)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cartao()
                .entrada(2)

                if transacao.fotoDoTalao != nil {
                    Button {
                        mostrarTalao = true
                    } label: {
                        LinhaDeFormulario(rotulo: "Ver talão original", simbolo: "camera", mostrarChevron: false) {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Tema.placeholder)
                        }
                        .padding(.horizontal, 18)
                        .cartao()
                    }
                    .buttonStyle(EscalaAoTocar())
                    .entrada(3)
                }

                BotaoLume(titulo: "Editar movimento", simbolo: "pencil", estilo: .secundario) { aoEditar() }
                    .padding(.top, 4)
                    .entrada(3)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            // Folha: o × à mesma distância do topo e do lado (segue o canto).
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .sheet(isPresented: $mostrarTalao) {
            if let dados = transacao.fotoDoTalao, let imagem = UIImage(data: dados) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Também com fechar à vista — arrastar não é óbvio para todos.
                        CabecalhoDeEcra(
                            legenda: titulo,
                            titulo: "Talão original",
                            aoVoltar: { mostrarTalao = false },
                            simboloDeVoltar: "xmark"
                        )
                        Image(uiImage: imagem)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: Tema.Raio.campo))
                            .accessibilityLabel("Fotografia do talão")
                    }
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.top, Tema.topoDaFolha)
                    .padding(.bottom, 16)
                }
                .background(Tema.fundo)
                .presentationDragIndicator(.visible)
            }
        }
    }

    private var titulo: String { transacao.loja ?? transacao.descricao }

    /// O ícone da linha Origem acompanha o modo de registo.
    private var simboloDaOrigem: String {
        switch transacao.origem {
        case .talao: "camera"
        case .voz: "mic"
        case .texto: "text.alignleft"
        case .manual: "hand.tap"
        case .applePay: "wallet.pass.fill"
        case .extrato: "doc.text"
        case .alerta: "bell"
        }
    }

    private var nomeDaConta: String {
        // O nome real ("Revolut"), como no subtítulo das linhas da lista.
        transacao.conta?.nome ?? "—"
    }

    /// "28 out. 2026, 13:20". À meia-noite em ponto é um movimento sem
    /// hora (contas fixas, registos só com a data): a hora fica de fora,
    /// como nas linhas da lista.
    private var dataCompleta: String {
        let localidade = FormatadorDeMoeda.localidade
        let mesmoAno = Calendar.current.isDate(transacao.data, equalTo: .now, toGranularity: .year)
        let dia = mesmoAno
            ? transacao.data.formatted(.dateTime.day().month(.abbreviated).locale(localidade))
            : transacao.data.formatted(.dateTime.day().month(.abbreviated).year().locale(localidade))
        let componentes = Calendar.current.dateComponents([.hour, .minute], from: transacao.data)
        guard componentes.hour != 0 || componentes.minute != 0 else { return dia }
        let hora = transacao.data.formatted(.dateTime.hour().minute().locale(localidade))
        return "\(dia), \(hora)"
    }

    private var valorFormatado: String {
        let texto = FormatadorDeMoeda.texto(transacao.valor)
        return transacao.tipo == .receita ? "+\(texto)" : "−\(texto)"
    }

    private var divisor: some View {
        Divider().overlay(Tema.separador)
    }
}

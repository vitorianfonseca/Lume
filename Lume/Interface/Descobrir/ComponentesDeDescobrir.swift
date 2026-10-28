import SwiftUI

// As peças do Descobrir. A regra da Lume vale aqui também: linha para a
// interface (ações, setas), ouro 3D para as coisas (temas, direitos,
// deduções) — nada de mosaicos bege com um símbolo solto.

extension TemaDoDescobrir {
    /// O símbolo do ícone dourado. Casa, trabalho e poupar têm render próprio.
    var simboloDourado: String {
        switch self {
        case .apoios: "hand.raised.fill"
        case .recupera: "arrow.uturn.backward"
        case .irs: "doc.text.fill"
        case .trabalho: "briefcase.fill"
        case .casa: "house.fill"
        case .poupar: "banknote.fill"
        case .momentos: "sparkles"
        case .contratos: "signature"
        case .protecao: "shield.fill"
        case .explica: "text.viewfinder"
        }
    }

    /// A frase por baixo do título, na grelha de temas.
    var subtitulo: String {
        switch self {
        case .apoios: String(localized: "O que o Estado te pode dar")
        case .recupera: String(localized: "Dinheiro esquecido em teu nome")
        case .irs: String(localized: "Deduções e prazos do ano")
        case .trabalho: String(localized: "Recibos verdes ou empresa")
        case .casa: String(localized: "Comprar, arrendar, crédito")
        case .poupar: String(localized: "Fundo de emergência e PPR")
        case .momentos: String(localized: "Bebé, casamento, mudança")
        case .contratos: String(localized: "Fidelizações e garantias")
        case .protecao: String(localized: "Seguros e burlas")
        case .explica: String(localized: "Uma carta ou fatura, em simples")
        }
    }
}

/// O ícone dourado de um tema.
struct IconeDeTema: View {
    let tema: TemaDoDescobrir
    var lado: CGFloat = 44

    /// Casa, trabalho e poupar têm render próprio do Descobrir, no mesmo
    /// mosaico dourado com símbolo marfim dos outros temas.
    private var render: String? {
        switch tema {
        case .casa: "IconeDescobrir-casa"
        case .trabalho: "IconeDescobrir-trabalho"
        case .poupar: "IconeDescobrir-poupar"
        default: nil
        }
    }

    var body: some View {
        if let render {
            Image(render)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: lado, height: lado)
                .shadow(color: Tema.sombraDoOuro.opacity(0.15), radius: 2, y: 1)
                .accessibilityHidden(true)
        } else {
            IconeDourado(simbolo: tema.simboloDourado, lado: lado)
        }
    }
}

/// Toque nos cartões e linhas do Descobrir: afunda com mola e dá um toque
/// leve, como os botões da Lume.
struct ToqueDeCartao: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .brightness(configuration.isPressed ? -0.015 : 0)
            .animation(.spring(response: 0.26, dampingFraction: 0.68), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, carregado in
                carregado ? .impact(weight: .light, intensity: 0.6) : nil
            }
    }
}

// MARK: - Datas

/// Uma folha de calendário: o mês numa faixa castanha, o dia grande.
/// Fica âmbar quando o prazo está a menos de uma semana.
struct FolhaDeCalendario: View {
    let data: Date
    var urgente = false
    var lado: CGFloat = 44

    private var mes: String {
        data.formatted(.dateTime.month(.abbreviated).locale(FormatadorDeMoeda.localidade))
            .replacingOccurrences(of: ".", with: "")
            .uppercased()
    }

    private var dia: String {
        data.formatted(.dateTime.day().locale(FormatadorDeMoeda.localidade))
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(mes)
                .font(Tema.fonte(lado * 0.2, .bold))
                .tracking(0.6)
                .foregroundStyle(Color(claro: 0xFFFBF2, escuro: 0x1C1A17))
                .frame(maxWidth: .infinity)
                .frame(height: lado * 0.34)
                .background(urgente ? Tema.aviso : Tema.castanho)
            Text(dia)
                .font(Tema.fonte(lado * 0.42, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.tinta)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Tema.superficie)
        }
        .frame(width: lado, height: lado * 1.06)
        .clipShape(RoundedRectangle(cornerRadius: lado * 0.26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: lado * 0.26, style: .continuous)
                .strokeBorder(Tema.separador, lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.06), radius: 3, y: 2)
        .accessibilityHidden(true)
    }
}

/// "Hoje", "Amanhã", "Daqui a 12 dias".
func textoDeQuando(_ dias: Int) -> String {
    switch dias {
    case 0: String(localized: "Hoje")
    case 1: String(localized: "Amanhã")
    default: String(localized: "Daqui a \(dias) dias")
    }
}

// MARK: - Passos

/// Passos ligados por um fio fino — só para o que é mesmo uma sequência
/// (como pedir, como verificar, o que fazer).
struct PassosLigados: View {
    let passos: [String]
    var tamanho: CGFloat = 14

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(passos.enumerated()), id: \.offset) { indice, passo in
                let ultimo = indice == passos.count - 1
                HStack(alignment: .top, spacing: 12) {
                    Text("\(indice + 1)")
                        .font(Tema.fonte(12, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.castanho)
                        .frame(width: 24, height: 24)
                        .background(Tema.cafe, in: Circle())
                        .overlay(Circle().strokeBorder(Tema.castanho.opacity(0.22), lineWidth: 0.75))
                    Text(passo)
                        .font(Tema.fonte(tamanho))
                        .foregroundStyle(Tema.tinta)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)
                        .padding(.bottom, ultimo ? 0 : 18)
                    Spacer(minLength: 0)
                }
                .background(alignment: .leading) {
                    if !ultimo {
                        Rectangle()
                            .fill(Tema.castanho.opacity(0.2))
                            .frame(width: 1.5)
                            .padding(.top, 28)
                            .padding(.bottom, 4)
                            .padding(.leading, 11.25)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Direitos

/// Em que lista está um direito.
enum SituacaoDoDireito {
    case temDireito, quase, talvez, futuro

    init?(_ resultado: ResultadoDeDireito, em lista: ResultadoDosDireitos) {
        if lista.temDireito.contains(where: { $0.id == resultado.id }) { self = .temDireito }
        else if lista.quase.contains(where: { $0.id == resultado.id }) { self = .quase }
        else if lista.talvez.contains(where: { $0.id == resultado.id }) { self = .talvez }
        else if lista.futuro.contains(where: { $0.id == resultado.id }) { self = .futuro }
        else { return nil }
    }

    var titulo: String {
        switch self {
        case .temDireito: String(localized: "Tens direito")
        case .quase: String(localized: "Quase")
        case .talvez: String(localized: "Talvez")
        case .futuro: String(localized: "Mais tarde")
        }
    }

    var simbolo: String {
        switch self {
        case .temDireito: "checkmark.seal.fill"
        case .quase: "circle.lefthalf.filled"
        case .talvez: "questionmark.circle.fill"
        case .futuro: "hourglass"
        }
    }
}

/// A cápsula com a situação de um direito.
struct CapsulaDeSituacao: View {
    let situacao: SituacaoDoDireito

    var body: some View {
        Label(situacao.titulo, systemImage: situacao.simbolo)
            .font(Tema.fonte(12, .semibold))
            .foregroundStyle(Tema.castanho)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(
                situacao == .temDireito ? Tema.cafe : Tema.bege,
                in: Capsule()
            )
    }
}

/// "Fonte: …" e "Revisto em …" no fim de cada regra — sempre à vista. Uma
/// regra fora do prazo de validade leva a etiqueta "A rever".
struct RodapeDeFontes: View {
    let fontes: [Fonte]
    let revistoEm: String
    var aRever = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if aRever {
                Label("A rever", systemImage: "exclamationmark.triangle.fill")
                    .font(Tema.fonte(11, .semibold))
                    .foregroundStyle(Tema.aviso)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Tema.fundoDoAviso, in: Capsule())
            }
            ForEach(fontes, id: \.url) { fonte in
                Link(destination: fonte.url) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "building.columns")
                            .font(.system(size: 10, weight: .semibold))
                        Text(fonte.titulo)
                            .multilineTextAlignment(.leading)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .font(Tema.fonte(12, .medium))
                    .foregroundStyle(Tema.castanho)
                }
            }
            Text("Revisto em \(Self.dataLegivel(revistoEm))")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
        }
    }

    /// "2026-10-01" → "1 out. 2026"; um texto que não é data fica como está.
    static func dataLegivel(_ texto: String, calendario: Calendar = .current) -> String {
        guard let data = DataDoPacote.ler(texto, calendario: calendario) else { return texto }
        return data.formatted(.dateTime.day().month(.abbreviated).year().locale(FormatadorDeMoeda.localidade))
    }
}

/// "até 1 200 €/ano · estimativa" — nunca um valor certo.
struct EtiquetaDeEstimativa: View {
    let estimativa: Estimativa

    init(_ estimativa: Estimativa) { self.estimativa = estimativa }

    static func sufixo(_ estimativa: Estimativa) -> String {
        switch estimativa.periodo {
        case "mes": String(localized: "/mês")
        case "ano": String(localized: "/ano")
        default: ""
        }
    }

    static func texto(_ estimativa: Estimativa) -> String {
        String(localized: "até \(FormatadorDeMoeda.textoInteiroAgrupado(estimativa.maximo)) €\(sufixo(estimativa)) · estimativa")
    }

    var body: some View {
        HStack(spacing: 4) {
            Text("até \(FormatadorDeMoeda.textoInteiroAgrupado(estimativa.maximo)) €\(Self.sufixo(estimativa))")
                .font(Tema.fonte(12, .semibold))
                .monospacedDigit()
                .foregroundStyle(Tema.castanho)
            Text("estimativa")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
        }
        .padding(.horizontal, 9)
        .frame(height: 24)
        .background(Tema.cafe, in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Cartões

/// Um dos temas na grelha do Descobrir.
struct CartaoDeTema: View {
    let tema: TemaDoDescobrir

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IconeDeTema(tema: tema, lado: 46)
            Spacer(minLength: 18)
            Text(tema.titulo)
                .font(Tema.fonte(15, .semibold))
                .foregroundStyle(Tema.tinta)
                .lineLimit(2)
                .padding(.bottom, 4)
            Text(tema.subtitulo)
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        .cartao()
        .contentShape(RoundedRectangle(cornerRadius: Tema.Raio.cartao))
    }
}

// MARK: - Esqueleto dos ecrãs

/// O esqueleto de todos os ecrãs que se abrem a partir do Descobrir (temas,
/// direitos, guias): cabeçalho com voltar e o ícone do tema, os blocos e a
/// nota de rodapé. Um só sítio para margens e espaçamentos — antes cada
/// ecrã tinha os seus e iam divergindo.
struct EcraDoDescobrir<Conteudo: View>: View {
    let titulo: String
    var legenda = String(localized: "Descobrir")
    let tema: TemaDoDescobrir
    /// 24 entre blocos nos temas; 20 nas páginas de leitura (direito, guia).
    var espacamento: CGFloat = 24
    @ViewBuilder var conteudo: () -> Conteudo

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: espacamento) {
                // O ícone vai na linha do voltar: 40 pt, o mesmo tamanho do botão.
                CabecalhoDeEcra(legenda: legenda, titulo: titulo, aoVoltar: { dismiss() }) {
                    IconeDeTema(tema: tema, lado: 40)
                }
                conteudo()
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Tema.fundo)
        .navigationTitle(titulo)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Um título de secção com o conteúdo por baixo — sempre 12 pt entre os dois.
struct SeccaoDoDescobrir<Conteudo: View>: View {
    let titulo: String
    @ViewBuilder var conteudo: () -> Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: titulo)
            conteudo()
        }
    }
}

/// Uma lista de linhas tocáveis num só cartão (guias, direitos, prazos).
struct CartaoDeLinhas<Conteudo: View>: View {
    @ViewBuilder var conteudo: () -> Conteudo

    var body: some View {
        VStack(spacing: 0) { conteudo() }
            .padding(.vertical, 4)
            .cartao()
    }
}

/// Uma ligação discreta com seta, no fundo de um cartão ("Abrir contas fixas").
struct LigacaoComSeta: View {
    let titulo: LocalizedStringKey

    var body: some View {
        HStack(spacing: 4) {
            Text(titulo)
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
        }
        .font(Tema.fonte(14, .medium))
        .foregroundStyle(Tema.castanho)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// Uma secção num cartão branco: título pequeno e o conteúdo por baixo.
struct CartaoDeSeccao<Conteudo: View>: View {
    let titulo: String
    var simbolo: String?
    @ViewBuilder var conteudo: () -> Conteudo

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 7) {
                if let simbolo {
                    Image(systemName: simbolo)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Tema.castanho)
                }
                Text(titulo.traduzido)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
            }
            .accessibilityAddTraits(.isHeader)
            conteudo()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
    }
}

/// Uma divisória entre linhas de um cartão, a começar depois do ícone.
struct Divisoria: View {
    var recuo: CGFloat = 16

    var body: some View {
        Rectangle().fill(Tema.separador).frame(height: 0.5).padding(.leading, recuo)
    }
}

/// A nota de rodapé de todos os ecrãs do Descobrir.
struct AvisoInformativo: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 12, weight: .medium))
                .padding(.top, 1)
            Text("Isto é informação, não aconselhamento. Confirma sempre na fonte oficial.")
                .font(Tema.fonte(12))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Tema.tintaSuave)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

import SwiftData
import SwiftUI

/// "Apoios e direitos": o resultado do motor em quatro listas, a partir das
/// respostas ao questionário.
struct ApoiosView: View {
    enum Segmento: Hashable, CaseIterable {
        case temDireito, quase, talvez, futuro

        var titulo: String {
            switch self {
            case .temDireito: String(localized: "Tens direito")
            case .quase: String(localized: "Quase")
            case .talvez: String(localized: "Talvez")
            // A mesma palavra da cápsula do detalhe ("Mais tarde").
            case .futuro: String(localized: "Mais tarde")
            }
        }
    }

    @Environment(\.modelContext) private var contexto
    @Environment(EstadoDoDescobrir.self) private var estado

    @State private var segmento = Segmento.temDireito
    @State private var aResponder = false
    @State private var direitoAberto: ResultadoDeDireito?

    private func lista(_ segmento: Segmento) -> [ResultadoDeDireito] {
        switch segmento {
        case .temDireito: estado.resultado.temDireito
        case .quase: estado.resultado.quase
        case .talvez: estado.resultado.talvez
        case .futuro: estado.resultado.futuro
        }
    }

    var body: some View {
        EcraDoDescobrir(titulo: String(localized: "Apoios e direitos"), tema: .apoios, explicacao: BotaoDeExplicacao(titulo: "Apoios e direitos", introducao: "O resultado das tuas respostas, em quatro listas.", pontos: [
            PontoDeExplicacao("checkmark.seal.fill", "Tens direito", "Pelas tuas respostas, cumpres as condições."),
            PontoDeExplicacao("circle.lefthalf.filled", "Quase", "Falta um passo, que aparece em cada linha."),
            PontoDeExplicacao("questionmark.circle.fill", "Talvez", "Faltam respostas para saber."),
            PontoDeExplicacao("hourglass", "Mais tarde", "Ainda não se aplica, mas pode vir a aplicar-se."),
            PontoDeExplicacao("lock", "Respostas privadas", "Ficam só no teu iPhone. Quanto mais respondes, mais certo fica o resultado."),
        ])) {
            cartaoDoQuestionario.entrada(0)
            VStack(alignment: .leading, spacing: 12) {
                SeletorSegmentado(opcoes: Segmento.allCases, escolhida: $segmento) { opcao in
                    let total = lista(opcao).count
                    return total > 0 ? "\(opcao.titulo) \(total)" : opcao.titulo
                }
                linhas
                    .id(segmento)
                    .transition(.opacity.combined(with: .offset(y: 6)))
            }
            .entrada(1)
        }
        .navigationDestination(item: $direitoAberto) { resultado in
            DetalheDoDireitoView(resultado: resultado)
        }
        .fullScreenCover(isPresented: $aResponder) {
            if let pacote = estado.pacote {
                QuestionarioView(pacote: pacote)
            }
        }
        .onAppear {
            prepararParaCapturas()
            marcarComoVistos()
        }
        .onChange(of: estado.resultado.temDireito.map(\.id)) { marcarComoVistos() }
    }

    /// O "Para ti" só anuncia direitos novos: os que já se viram aqui saem.
    private func marcarComoVistos() {
        let ids = estado.resultado.temDireito.map(\.id)
        guard !ids.isEmpty else { return }
        let perfil = PerfilFinanceiro.atual(em: contexto)
        let novos = ids.filter { !perfil.direitosVistos.contains($0) }
        guard !novos.isEmpty else { return }
        perfil.direitosVistos += novos
        try? contexto.save()
    }

    // MARK: - Questionário

    private var cartaoDoQuestionario: some View {
        let progresso = estado.progressoDoQuestionario
        let completo = progresso >= 1
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Group {
                        if completo { Text("Questionário completo") }
                        else if progresso > 0 { Text("Questionário a meio") }
                        else { Text("Começa pelo questionário") }
                    }
                        .font(Tema.fonte(18, .semibold))
                        .foregroundStyle(Tema.tinta)
                    Text(completo
                         ? String(localized: "Mudou alguma coisa? Revê as respostas.")
                         : String(localized: "Quanto mais respondes, mais certo fica."))
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                AnelDoMes(fracao: progresso, lado: 62, rotulo: "feito", descricao: "do questionário respondido")
            }
            BotaoLume(
                titulo: completo ? String(localized: "Rever respostas") : (progresso > 0 ? String(localized: "Continuar") : String(localized: "Começar")),
                simbolo: completo ? "pencil" : "arrow.right",
                fundoPersonalizado: Tema.superficie
            ) {
                aResponder = true
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    // MARK: - Linhas

    @ViewBuilder
    private var linhas: some View {
        let resultados = lista(segmento)
        if resultados.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: segmento == .temDireito ? "sparkle.magnifyingglass" : "tray")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(Tema.castanho)
                    .frame(width: 52, height: 52)
                    .background(Tema.bege, in: Circle())
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text(vazio.titulo)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.center)
                Text(vazio.linha)
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                // Sem nada confirmado, o vazio leva logo ao que o resolve.
                if segmento == .temDireito && estado.progressoDoQuestionario < 1 {
                    BotaoLume(titulo: String(localized: "Responder ao questionário"), estilo: .texto) {
                        aResponder = true
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .padding(.horizontal, 24)
            .cartao()
        } else {
            VStack(spacing: 0) {
                ForEach(Array(resultados.enumerated()), id: \.element.id) { indice, resultado in
                    if indice > 0 { Divisoria(recuo: 70) }
                    Button { direitoAberto = resultado } label: {
                        LinhaDeDireito(resultado: resultado, nota: nota(resultado))
                    }
                    .buttonStyle(ToqueDeCartao())
                }
            }
            .padding(.vertical, 4)
            .cartao()
        }
    }

    /// O estado vazio de cada segmento: um título curto e uma linha.
    private var vazio: (titulo: String, linha: String) {
        switch segmento {
        case .temDireito: (String(localized: "Ainda nada confirmado"), String(localized: "Responde ao questionário para descobrir."))
        case .quase: (String(localized: "Nada a um passo"), String(localized: "Os que estão quase aparecem aqui."))
        case .talvez: (String(localized: "Nada à espera de respostas"), String(localized: "Os que precisam de respostas aparecem aqui."))
        case .futuro: (String(localized: "Nada para mais tarde"), String(localized: "Os que valem mais à frente aparecem aqui."))
        }
    }

    /// O que aparece por baixo do título, conforme o segmento.
    private func nota(_ resultado: ResultadoDeDireito) -> String? {
        switch segmento {
        case .temDireito: return nil
        case .quase: return resultado.passoEmFalta.map { String(localized: "Falta: \($0)") }
        case .talvez:
            guard let pacote = estado.pacote,
                  let pergunta = LeituraDeRespostas.emFalta(resultado.direito, pacote: pacote, respostas: estado.respostas).first
            else { return String(localized: "Faltam respostas para saber.") }
            return String(localized: "Responde a «\(pergunta.texto)» para saber.")
        case .futuro: return resultado.direito.futuroTexto
        }
    }

    // MARK: - Capturas (só em Debug)

    /// "-respostas campo=valor;…" preenche o perfil; "-segmento quase" escolhe
    /// o segmento; "-questionario" abre o questionário. Só para capturas.
    private func prepararParaCapturas() {
        #if DEBUG
        let argumentos = UserDefaults.standard
        if let texto = argumentos.string(forKey: "respostas") {
            var respostas = Respostas()
            for par in texto.split(separator: ";") {
                let partes = par.split(separator: "=", maxSplits: 1).map(String.init)
                guard partes.count == 2 else { continue }
                let valor = partes[1]
                respostas[partes[0]] = switch valor {
                case "sim": .booleano(true)
                case "nao": .booleano(false)
                case "?": .naoSei
                default:
                    if valor.count == 10, let data = DataDoPacote.ler(valor, calendario: .current) {
                        .data(data)
                    } else if let numero = Decimal(string: valor, locale: Locale(identifier: "en_US_POSIX")) {
                        .numero(numero)
                    } else {
                        .texto(valor)
                    }
                }
            }
            PerfilFinanceiro.atual(em: contexto).respostas = respostas
            try? contexto.save()
        }
        switch argumentos.string(forKey: "segmento") {
        case "quase": segmento = .quase
        case "talvez": segmento = .talvez
        case "futuro": segmento = .futuro
        default: break
        }
        if CommandLine.arguments.contains("-questionario") { aResponder = true }
        if let id = argumentos.string(forKey: "direito") {
            // O motor recalcula depois das respostas de teste: espera um pouco.
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                direitoAberto = [estado.resultado.temDireito, estado.resultado.quase, estado.resultado.talvez, estado.resultado.futuro]
                    .joined().first { $0.id == id }
            }
        }
        #endif
    }
}

struct LinhaDeDireito: View {
    let resultado: ResultadoDeDireito
    let nota: String?

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            IconeDeTema(tema: resultado.direito.tema, lado: 40)
            VStack(alignment: .leading, spacing: 5) {
                Text(resultado.direito.titulo)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.leading)
                if let nota {
                    Text(nota)
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if resultado.direito.estimativa != nil || resultado.aRever {
                    HStack(spacing: 6) {
                        if let estimativa = resultado.direito.estimativa {
                            EtiquetaDeEstimativa(estimativa)
                        }
                        if resultado.aRever {
                            Text("A rever")
                                .font(Tema.fonte(11, .semibold))
                                .foregroundStyle(Tema.aviso)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tema.tintaFosca)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

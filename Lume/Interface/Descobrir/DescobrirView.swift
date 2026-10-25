import SwiftUI

/// O separador Descobrir: o mundo à volta do teu dinheiro.
struct DescobrirView: View {
    @Environment(EstadoDoDescobrir.self) private var estado
    @State private var caminho = NavigationPath()

    private let colunas = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack(path: $caminho) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CabecalhoDeEcra(legenda: "O mundo à volta do teu dinheiro", titulo: "Descobrir")

                    if estado.erro != nil {
                        EstadoVazio(
                            ilustracao: .lupa,
                            titulo: "Não foi possível carregar as regras",
                            texto: "Volta a tentar depois de atualizar a app."
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                    } else {
                        destaque
                        proximosPrazos
                        grelhaDeTemas
                        AvisoInformativo()
                    }
                }
                .padding(.horizontal, Tema.margemDoEcra)
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
            .background(Tema.fundo)
            .navigationTitle("Descobrir")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: TemaDoDescobrir.self) { tema in
                Self.destino(tema)
            }
            .navigationDestination(for: Guia.self) { GuiaView(guia: $0) }
            .navigationDestination(for: ResultadoDeDireito.self) { DetalheDoDireitoView(resultado: $0) }
        }
        .onAppear(perform: atenderPedido)
        .onChange(of: estado.temaPedido) { atenderPedido() }
    }

    /// O ecrã de cada tema. Os que ainda não existem mostram "Em breve".
    @ViewBuilder
    static func destino(_ tema: TemaDoDescobrir) -> some View {
        switch tema {
        case .apoios: ApoiosView()
        case .recupera: RecuperaView()
        case .irs: IRSView()
        case .trabalho: TrabalhoView()
        case .casa: CasaView()
        case .poupar, .momentos, .contratos, .protecao: TemaView(tema: tema)
        default: EmBreveView(tema: tema)
        }
    }

    /// Um aviso "Para ti" do Resumo pede um tema: abre-o por cima do hub.
    private func atenderPedido() {
        guard let tema = estado.temaPedido else { return }
        caminho = NavigationPath([tema])
        estado.temaPedido = nil
    }

    // MARK: - Destaque

    private var destaque: some View {
        let valor = estado.resultado.valorEstimadoMaximo
        let progresso = estado.progressoDoQuestionario
        return VStack(alignment: .leading, spacing: 14) {
            Legenda("Apoios e direitos")
            if valor > 0 {
                Text("Encontrámos até \(FormatadorDeMoeda.textoInteiroAgrupado(valor)) € para ti")
                    .font(Tema.fonte(24, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Estimativa por ano, a partir das tuas respostas.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            } else {
                Text(progresso > 0 ? "Continua o questionário" : "Descobre a que tens direito")
                    .font(Tema.fonte(22, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Umas perguntas rápidas. As respostas ficam só no teu iPhone.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
            }
            if progresso < 1 {
                VStack(alignment: .leading, spacing: 6) {
                    BarraDeProgresso(fracao: progresso)
                    Text("\(Int((progresso * 100).rounded()))% respondido")
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                }
            }
            BotaoLume(
                titulo: valor > 0 ? "Ver os apoios" : (progresso > 0 ? "Continuar" : "Começar"),
                simbolo: "arrow.right",
                fundoPersonalizado: Tema.superficie
            ) {
                caminho = NavigationPath([TemaDoDescobrir.apoios])
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    // MARK: - Próximos prazos

    @ViewBuilder
    private var proximosPrazos: some View {
        let prazos = Array(estado.prazos.prefix(3))
        if !prazos.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                TituloDeSeccao(titulo: "Próximos prazos")
                VStack(spacing: 0) {
                    ForEach(Array(prazos.enumerated()), id: \.element.id) { indice, marcado in
                        if indice > 0 {
                            Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 64)
                        }
                        Button { caminho = NavigationPath([marcado.prazo.tema]) } label: {
                            LinhaDePrazo(marcado: marcado)
                        }
                        .buttonStyle(EscalaAoTocar())
                    }
                }
                .padding(.vertical, 4)
                .cartao()
            }
        }
    }

    // MARK: - Temas

    private var grelhaDeTemas: some View {
        VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "Temas")
            LazyVGrid(columns: colunas, spacing: 12) {
                ForEach(TemaDoDescobrir.allCases) { tema in
                    Button { caminho = NavigationPath([tema]) } label: {
                        CartaoDeTema(tema: tema, subtitulo: Self.subtitulo(tema))
                    }
                    .buttonStyle(EscalaAoTocar())
                }
            }
        }
    }

    static func subtitulo(_ tema: TemaDoDescobrir) -> String {
        switch tema {
        case .apoios: "O que o Estado te pode dar"
        case .recupera: "Dinheiro esquecido em teu nome"
        case .irs: "Deduções e prazos do ano"
        case .trabalho: "Recibos verdes ou empresa"
        case .casa: "Comprar, arrendar, crédito"
        case .poupar: "Fundo de emergência e PPR"
        case .momentos: "Bebé, casamento, mudança"
        case .contratos: "Fidelizações e garantias"
        case .protecao: "Seguros e burlas"
        case .explica: "Uma carta ou fatura, em simples"
        }
    }
}

/// "15 NOV · Entrega do IRS · daqui a 20 dias".
struct LinhaDePrazo: View {
    let marcado: PrazoMarcado

    private var quando: String {
        switch marcado.diasAte {
        case 0: "Hoje"
        case 1: "Amanhã"
        default: "Daqui a \(marcado.diasAte) dias"
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(marcado.data.formatted(.dateTime.day().locale(FormatadorDeMoeda.localidade)))
                    .font(Tema.fonte(17, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(marcado.data.formatted(.dateTime.month(.abbreviated).locale(FormatadorDeMoeda.localidade)).uppercased())
                    .font(Tema.fonte(10, .medium))
                    .foregroundStyle(Tema.tintaSuave)
            }
            .frame(width: 38, height: 42)
            .background(Tema.bege, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(marcado.prazo.titulo)
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tinta)
                    .multilineTextAlignment(.leading)
                Text(quando)
                    .font(Tema.fonte(12))
                    .foregroundStyle(marcado.diasAte <= 7 ? Tema.aviso : Tema.tintaSuave)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tema.tintaFosca)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

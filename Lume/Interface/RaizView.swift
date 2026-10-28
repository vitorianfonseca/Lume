import SwiftData
import SwiftUI
import UIKit

/// Navegação: Movimentos · Planear · Resumo (no meio) · Descobrir ·
/// Registar (+ dourado, na ponta, onde o polegar chega). O Perfil abre
/// pelo avatar do Resumo. Ícones nunca em preto puro.
struct RaizView: View {
    enum Separador: Hashable {
        case resumo, movimentos, registar, planear, documentos, descobrir, lumi
    }

    // A app abre logo no Registar — é a ação mais provável ao abrir a app.
    @State private var separador = Separador.registar
    /// O separador do TabView por baixo enquanto a Lumi está aberta.
    @State private var ultimoDaBarra: Separador = .registar
    /// Abrir a câmara de documentos assim que o separador aparecer.
    @State private var digitalizarAgora = false
    @State private var modoDeRegisto = ModoDeRegisto.texto
    @State private var pedidoDeEscuta = 0
    @State private var tecladoVisivel = false
    @State private var abrirRendimento = false
    @State private var abrirPerfil = false
    @State private var abrirPlus = false
    /// Ao mudar a moeda no Perfil, os ecrãs voltam a desenhar-se com ela.
    @AppStorage(Moeda.chave, store: UserDefaults(suiteName: Moeda.grupo)) private var codigoDaMoeda = ""
    @State private var estadoDoDescobrir = EstadoDoDescobrir()
    @AppStorage("viuBoasVindas") private var viuBoasVindas = false
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    @Query private var garantias: [Garantia]
    @Query(sort: \PerfilFinanceiro.atualizadoEm, order: .reverse) private var perfis: [PerfilFinanceiro]
    @Query private var estadosDeVerificacao: [EstadoDeVerificacao]

    // MARK: - Bloqueio com Face ID (Perfil → Privacidade)
    @AppStorage("bloqueioAtivo") private var bloqueioAtivo = false
    @AppStorage("bloqueioApos") private var bloqueioAposRaw = AtrasoDoBloqueio.imediato.rawValue
    /// Guardado (não só em memória) para sobreviver à app ser fechada de
    /// vez em segundo plano: ao reabrir, conta a partir desta hora, não de
    /// "agora", senão nunca voltaria a pedir Face ID depois de reiniciar.
    @AppStorage("ultimaVezAtivo") private var ultimaVezAtivoTimestamp: Double = 0
    @Environment(\.scenePhase) private var faseDeCena
    @Environment(\.modelContext) private var contexto
    /// O dia de hoje, para os prazos do Descobrir: muda à meia-noite e ao
    /// voltar à app, mesmo que ela tenha ficado aberta.
    @State private var hoje = Calendar.current.startOfDay(for: .now)
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    @AppStorage("codigoDeBloqueioAtivo") private var codigoAtivo = false
    @AppStorage("preferirCodigo") private var preferirCodigo = false
    @State private var autenticado: Bool
    @State private var aAutenticar: Bool
    @State private var erroDeAutenticacao: String?
    @State private var mostrarTeclado: Bool
    /// Só um `.background` a sério conta como "saiu da app". O ecrã do
    /// sistema do Face ID/código também passa a app por `.inactive`, e sem
    /// esta marca isso lia-se como "voltou da rua" e voltava a bloquear —
    /// um ciclo sem saída (ela ficou presa fora da própria app por isto).
    @State private var foiParaSegundoPlano = false
    /// O estalo dourado entre o "sim" do Face ID e a saída do ecrã.
    @State private var aAbrir = false
    /// Logo a seguir a desbloquear, o painel do Face ID ainda está a fechar
    /// e a app continua `.inactive` uns instantes. Sem esta marca o ecrã de
    /// bloqueio ficava à espera desse fim e saía de repente, sem animação —
    /// era o atraso que se sentia ao desbloquear.
    @State private var acabouDeDesbloquear = false
    /// Um pedido ao Face ID a decorrer (o `aAutenticar` já nasce verdadeiro,
    /// antes de haver pedido, por isso não chega para o saber).
    @State private var pedidoEmCurso = false

    private var atraso: AtrasoDoBloqueio { AtrasoDoBloqueio(rawValue: bloqueioAposRaw) ?? .imediato }

    /// Esconde todo o conteúdo: ou porque a app não está em primeiro plano
    /// (o seletor de apps nunca deve mostrar números), ou porque ainda não
    /// foi confirmada a identidade desde que voltou.
    private var mostrarBloqueio: Bool {
        guard bloqueioAtivo else { return false }
        if !autenticado || faseDeCena == .background { return true }
        return faseDeCena == .inactive && !acabouDeDesbloquear
    }

    init() {
        let definicoes = UserDefaults.standard
        let ativo = definicoes.bool(forKey: "bloqueioAtivo")
        let atrasoGuardado = AtrasoDoBloqueio(rawValue: definicoes.integer(forKey: "bloqueioApos")) ?? .imediato
        let ultima = Date(timeIntervalSinceReferenceDate: definicoes.double(forKey: "ultimaVezAtivo"))
        let precisaDeAutenticar = ativo
            && TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: .now, atraso: atrasoGuardado)
        self.autenticado = !precisaDeAutenticar
        // Já nasce "a confirmar" (ou com o teclado), para o botão
        // "Desbloquear" não piscar antes de o Face ID aparecer.
        let soCodigo = definicoes.bool(forKey: "codigoDeBloqueioAtivo") && definicoes.bool(forKey: "preferirCodigo")
        self._aAutenticar = State(initialValue: precisaDeAutenticar && !soCodigo)
        self._mostrarTeclado = State(initialValue: precisaDeAutenticar && soCodigo)
    }

    /// Muda quando as recorrentes mudam — reagenda as notificações.
    private var assinaturaDasRecorrentes: String {
        recorrentes
            .map { "\($0.nome)|\($0.diaDoMes)|\($0.ativa)|\($0.valor)" }
            .joined(separator: ";")
    }

    /// Muda quando as garantias mudam — reagenda as notificações.
    private var assinaturaDasGarantias: String {
        garantias
            .map { "\($0.id)|\($0.duracaoEmMeses)|\($0.prazoDeDevolucao?.timeIntervalSince1970 ?? 0)" }
            .joined(separator: ";")
    }

    @MainActor
    private func autenticar() async {
        // Preferência por código: nem tenta o Face ID.
        guard !(codigoAtivo && preferirCodigo) else {
            mostrarTeclado = true
            return
        }
        aAbrir = false
        aAutenticar = true
        erroDeAutenticacao = nil
        mostrarTeclado = false
        pedidoEmCurso = true
        let resultado = await AutenticadorLocal.autenticar()
        pedidoEmCurso = false
        switch resultado {
        case .sucesso:
            // `aAutenticar` muda aqui dentro, na mesma vez que `autenticado`
            // — mudar os dois em separado foi o que deixava a transição de
            // desbloqueio aos solavancos (um corte seguido de um desvanecer).
            desbloquear()
        case .falhou(let mensagem):
            aAutenticar = false
            // Com um código definido, a reserva é o próprio código da Lume,
            // não só tentar o Face ID outra vez.
            guard !codigoAtivo else {
                mostrarTeclado = true
                return
            }
            erroDeAutenticacao = mensagem.isEmpty ? nil : mensagem
        }
    }

    /// Chamado pelo Face ID e pelo código — sempre a mesma saída, com uma
    /// transição suave: a esta altura já está tudo confirmado, não há nada
    /// a esconder, por isso o desvanecer não arrisca mostrar números indevidamente.
    @MainActor
    private func desbloquear() {
        acabouDeDesbloquear = true
        ultimaVezAtivoTimestamp = Date.now.timeIntervalSinceReferenceDate
        // Só esta direção anima (entrar nunca, para não deixar passar um
        // fotograma do conteúdo por baixo ao bloquear).
        guard !reduzirMovimento else {
            withAnimation(.easeOut(duration: 0.2)) {
                aAutenticar = false
                mostrarTeclado = false
                autenticado = true
            }
            return
        }
        // 1) O estalo: o anel fecha-se, o cadeado salta, vibra.
        withAnimation(.snappy(duration: 0.25)) {
            aAutenticar = false
            aAbrir = true
        }
        // 2) Logo a seguir, o ecrã abre-se para a app (que vem de trás, a
        //    aproximar-se). Curto de propósito: confirma, não faz esperar.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            guard aAbrir else { return }
            withAnimation(.spring(duration: 0.5, bounce: 0.12)) {
                mostrarTeclado = false
                autenticado = true
            }
            try? await Task.sleep(for: .milliseconds(500))
            aAbrir = false
        }
    }

    @MainActor
    private func verificarCodigo(_ codigo: String) -> Bool {
        guard let guardado = CofreDeChaves.ler(CofreDeChaves.contaCodigoDeBloqueio), codigo == guardado else {
            return false
        }
        desbloquear()
        return true
    }

    var body: some View {
        // O TabView guarda o estado de cada ecrã; a barra do sistema fica
        // escondida e é substituída pela BarraDeSeparadores. A barra nativa
        // de Liquid Glass ignora a cor do indicador e dá a cada item a
        // largura do texto, o que tirava o "+" do centro.
        TabView(selection: selecao) {
            Tab(value: .resumo) {
                HojeView(
                    aoVerTudo: { irPara(.movimentos) },
                    aoDefinirRendimento: {
                        // O rendimento vive nas definições do Perfil.
                        abrirRendimento = true
                        abrirPerfil = true
                    },
                    aoRegistar: { modo in
                        modoDeRegisto = modo
                        irPara(.registar)
                    },
                    aoPlanear: { irPara(.planear) },
                    aoAbrirPerfil: { abrirPerfil = true },
                    aoAbrirDescobrir: { tema in
                        estadoDoDescobrir.temaPedido = tema
                        irPara(.descobrir)
                    }
                )
                .modifier(ConteudoDeSeparador())
            }
            Tab(value: .movimentos) {
                MovimentosView()
                    .modifier(ConteudoDeSeparador())
            }
            Tab(value: .registar) {
                RegistarView(modo: $modoDeRegisto, pedidoDeEscuta: pedidoDeEscuta, ativo: separador == .registar)
                    .modifier(ConteudoDeSeparador())
            }
            Tab(value: .planear) {
                OrcamentoView()
                    .modifier(ConteudoDeSeparador())
            }
            Tab(value: .descobrir) {
                DescobrirView()
                    .modifier(ConteudoDeSeparador())
            }
        }
        // Os Documentos e a Lumi ficam fora do TabView: com mais de cinco
        // separadores o iPhone mete os restantes num "Mais" automático.
        // Ficam por cima, com a mesma barra.
        .overlay {
            switch separador {
            case .documentos:
                NavigationStack {
                    DocumentosView(digitalizarAgora: $digitalizarAgora)
                }
                .modifier(ConteudoDeSeparador())
            case .lumi:
                LumiView(emSeparador: true)
                    .modifier(ConteudoDeSeparador())
                    .transition(.opacity)
            default:
                EmptyView()
            }
        }
        .environment(\.abrirDocumentos) { digitalizar in
            if digitalizar { digitalizarAgora = true }
            irPara(.documentos)
        }
        .id(codigoDaMoeda)
        .environment(estadoDoDescobrir)
        // O Descobrir recalcula ao abrir a app, quando as respostas mudam e
        // quando muda o dia (os prazos contam-se a partir de hoje).
        .task(id: chaveDoDescobrir) {
            recalcularDescobrir()
            await NotificadorDePrazos.agendar(estadoDoDescobrir.prazos)
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                hoje = Calendar.current.startOfDay(for: .now)
            }
        }
        .sheet(isPresented: $abrirPlus) { AssinaturaView() }
        .sheet(isPresented: $abrirPerfil, onDismiss: { abrirRendimento = false }) {
            DefinicoesView(abrirRendimento: $abrirRendimento, aoFechar: { abrirPerfil = false })
                .environment(estadoDoDescobrir)
        }
        .overlay(alignment: .bottom) {
            // Com o teclado aberto a barra sai de cena, como a nativa, em
            // vez de subir e ficar colada por cima do teclado.
            if !tecladoVisivel {
                BarraDeSeparadores(ativo: separador, aoEscolher: { irPara($0) }, aoDigitalizar: {
                    digitalizarAgora = true
                    irPara(.documentos)
                })
                    .ignoresSafeArea(.keyboard)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: tecladoVisivel)
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillShowNotification) {
                tecladoVisivel = true
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillHideNotification) {
                tecladoVisivel = false
            }
        }
        .tint(Tema.dourado)
        .sensoryFeedback(.selection, trigger: separador)
        .task(id: assinaturaDasRecorrentes) {
            await NotificadorDeRecorrentes.agendar(recorrentes)
        }
        .task {
            await NotificadorDoFecho.agendar()
        }
        .task(id: assinaturaDasGarantias) {
            await NotificadorDeGarantias.agendarTodas(garantias)
        }
        .fullScreenCover(isPresented: mostrarBoasVindas) {
            BoasVindasView { viuBoasVindas = true }
        }
        .onOpenURL { abrir($0) }
        #if DEBUG
        // Capturas de ecrã: `-abrir lume://descobrir/irs` ao arrancar.
        .task {
            let argumentos = CommandLine.arguments
            // -documentosDeExemplo: quatro documentos no banco, para capturas.
            if argumentos.contains("-documentosDeExemplo"),
               ((try? contexto.fetchCount(FetchDescriptor<Documento>())) ?? 0) == 0 {
                DocumentosDeExemplo.inserir(em: contexto)
            }
            if let i = argumentos.firstIndex(of: "-abrir"), i + 1 < argumentos.count, let url = URL(string: argumentos[i + 1]) {
                abrir(url)
            }
        }
        #endif
        // A app aproxima-se por trás do ecrã de bloqueio quando ele se abre.
        .scaleEffect(mostrarBloqueio && !reduzirMovimento ? 0.92 : 1)
        // Sem transição: o objetivo é esconder de imediato, uma animação
        // podia deixar passar um fotograma do conteúdo por baixo.
        .overlay {
            if mostrarBloqueio {
                BloqueioView(
                    aAutenticar: aAutenticar,
                    aAbrir: aAbrir,
                    erro: erroDeAutenticacao,
                    mostrarTeclado: mostrarTeclado,
                    autenticar: { Task { await autenticar() } },
                    verificarCodigo: verificarCodigo
                )
                // Só a saída anima (ver `desbloquear()`) — a entrada nunca,
                // para nunca deixar passar um fotograma do conteúdo por baixo.
                .transition(.asymmetric(
                    insertion: .identity,
                    removal: reduzirMovimento ? AnyTransition.opacity : AnyTransition(SaidaDoBloqueio())
                ))
            }
        }
        // No arranque a frio, "mostrarBloqueio" já nasce verdadeiro — sem
        // nenhuma transição de `faseDeCena` para o disparar, por isso pede-se
        // logo aqui, uma vez.
        .task {
            guard bloqueioAtivo, !autenticado, faseDeCena == .active else { return }
            await autenticar()
        }
        .onChange(of: faseDeCena) { _, nova in
            switch nova {
            case .background:
                foiParaSegundoPlano = true
                acabouDeDesbloquear = false
                ultimaVezAtivoTimestamp = Date.now.timeIntervalSinceReferenceDate
            case .active:
                hoje = Calendar.current.startOfDay(for: .now)
                acabouDeDesbloquear = false
                if TemporizadorDeBloqueio.devePedirAoAtivar(
                    bloqueioAtivo: bloqueioAtivo,
                    autenticado: autenticado,
                    aEsperar: aAutenticar,
                    pedidoEmCurso: pedidoEmCurso
                ) {
                    Task { await autenticar() }
                    break
                }
                // Sem ter passado por `.background` a sério, ou a meio de um
                // pedido já em curso (o ecrã do sistema a aparecer/desaparecer
                // também passa por aqui) — nunca é motivo para bloquear outra vez.
                guard bloqueioAtivo, foiParaSegundoPlano, !aAutenticar else { break }
                foiParaSegundoPlano = false
                guard TemporizadorDeBloqueio.deveBloquear(
                    desde: Date(timeIntervalSinceReferenceDate: ultimaVezAtivoTimestamp),
                    agora: .now,
                    atraso: atraso
                ) else { break }
                autenticado = false
                aAbrir = false
                // Já "a confirmar" neste fotograma: sem o botão a piscar.
                aAutenticar = !(codigoAtivo && preferirCodigo)
                Task { await autenticar() }
            default: break
            }
        }
    }

    /// As ligações do widget e do Centro de Controlo: lume://registar/voz,
    /// lume://movimentos, lume://planear, lume://descobrir, lume://plus, lume://lumi, lume://resumo.
    private func abrir(_ url: URL) {
        guard url.scheme == "lume" else { return }
        let destino = url.host() ?? ""
        let detalhe = url.pathComponents.last

        withAnimation(.snappy) {
            switch destino {
            case "registar":
                modoDeRegisto = switch detalhe {
                case "voz": .voz
                case "talao": .talao
                default: .texto
                }
                // "Já a ouvir": chegar por aqui em voz começa a gravar sozinho.
                if detalhe == "voz" { pedidoDeEscuta += 1 }
                irPara(.registar)
            case "movimentos": irPara(.movimentos)
            case "planear": irPara(.planear)
            case "descobrir":
                estadoDoDescobrir.temaPedido = detalhe.flatMap(TemaDoDescobrir.init(rawValue:))
                irPara(.descobrir)
            case "perfil":
                irPara(.resumo)
                abrirPerfil = true
            case "plus": abrirPlus = true
            case "lumi": irPara(.lumi)
            case "documentos":
                if detalhe == "digitalizar" { digitalizarAgora = true }
                irPara(.documentos)
            default: irPara(.resumo)
            }
        }
    }

    private var selecao: Binding<Separador> {
        Binding(
            get: { [.lumi, .documentos].contains(separador) ? ultimoDaBarra : separador },
            set: { novo in
                irPara(novo)
            }
        )
    }

    private var perfilAtual: PerfilFinanceiro { perfis.first ?? PerfilFinanceiro() }

    private var chaveDoDescobrir: [String] {
        let perfil = perfilAtual
        let dia = hoje.timeIntervalSince1970
        return [String(dia), perfil.respostasJSON.base64EncodedString(), perfil.direitosVistos.joined(separator: ",")]
            + estadosDeVerificacao.map { "\($0.idDaVerificacao)=\($0.estadoRaw)" }.sorted()
    }

    private func recalcularDescobrir() {
        estadoDoDescobrir.recalcular(perfil: perfilAtual, estados: estadosDeVerificacao, hoje: .now)
    }

    private func irPara(_ novo: Separador) {
        if ![.lumi, .documentos].contains(novo) { ultimoDaBarra = novo }
        separador = novo
    }

    private var mostrarBoasVindas: Binding<Bool> {
        Binding(
            get: { !viuBoasVindas },
            set: { if !$0 { viuBoasVindas = true } }
        )
    }
}

/// O que cada ecrã de separador precisa: esconder a barra do sistema,
/// reservar espaço para a barra própria. A troca é instantânea, como nas
/// apps do sistema: animar a chegada do ecrã inteiro só atrasava o conteúdo.
private struct ConteudoDeSeparador: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toolbarVisibility(.hidden, for: .tabBar)
            // O conteúdo com scroll acaba acima da barra, e não por baixo.
            .safeAreaPadding(.bottom, BarraDeSeparadores.altura)
    }
}

/// A barra de separadores da Lume, opaca, com a sombra dos cartões. Os seis
/// separadores têm a mesma largura; o ativo tem um fundo areia com o ícone
/// dourado. A Lumi tem o seu botão redondo à direita, na mesma linha: está
/// sempre à mão sem flutuar por cima do conteúdo (antes tapava valores).
private struct BarraDeSeparadores: View {
    /// Altura da cápsula de vidro, sem contar a margem inferior.
    static let altura: CGFloat = 62

    let ativo: RaizView.Separador
    let aoEscolher: (RaizView.Separador) -> Void
    var aoDigitalizar: () -> Void = {}

    @Namespace private var espacoDoIndicador

    private struct Item {
        let separador: RaizView.Separador
        let titulo: String
        let simbolo: String
    }

    private let itens: [Item] = [
        Item(separador: .resumo, titulo: String(localized: "Resumo"), simbolo: "house"),
        Item(separador: .movimentos, titulo: String(localized: "Movimentos"), simbolo: "list.bullet"),
        Item(separador: .registar, titulo: String(localized: "Registar"), simbolo: "plus.square.fill"),
        Item(separador: .planear, titulo: String(localized: "Planear"), simbolo: "creditcard"),
        Item(separador: .documentos, titulo: String(localized: "Documentos"), simbolo: "doc.text"),
        Item(separador: .descobrir, titulo: String(localized: "Descobrir"), simbolo: "sparkle.magnifyingglass"),
    ]

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(itens, id: \.separador) { item in
                    botao(item)
                }
            }
            .padding(5)
            .frame(height: Self.altura)
            // Fundo sólido (sem vidro): o conteúdo não se vê por baixo. Mesmo
            // contorno e sombra dos cartões, para parecer uma peça da app.
            .cartao(raio: Self.altura / 2)

            BotaoDaLumi(
                ativo: ativo == .lumi,
                acao: { aoEscolher(.lumi) },
                aoAbrirDocumentos: { aoEscolher(.documentos) },
                aoDigitalizar: aoDigitalizar
            )
            .frame(width: Self.altura, height: Self.altura)
        }
        .padding(.horizontal, 16)
        .animation(.snappy(duration: 0.25), value: ativo)
    }

    private func botao(_ item: Item) -> some View {
        let selecionado = item.separador == ativo
        let eRegistar = item.separador == .registar
        return Button {
            aoEscolher(item.separador)
        } label: {
            // Só o ícone, sem o nome por baixo — ela quis a barra mais limpa.
            Group {
                if eRegistar {
                    // O "+" em ouro polido, render 3D como as ilustrações.
                    Image("BotaoRegistar")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 30, height: 28)
                        .shadow(color: Tema.sombraDoOuro.opacity(0.25), radius: 2, y: 1)
                } else {
                    // O ativo com o dourado do texto; os outros em cinzento.
                    // Ao escolher, o ícone dá um pequeno salto.
                    Image(systemName: item.simbolo)
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(selecionado ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
                        .symbolEffect(.bounce.down, options: .speed(1.6), value: selecionado)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                // O indicador areia desliza entre os separadores.
                // Com margem por dentro, para nunca encostar ao rebordo da barra.
                if selecionado {
                    Capsule()
                        .fill(Tema.areia)
                        .padding(.vertical, 3)
                        .padding(.horizontal, 1)
                        .matchedGeometryEffect(id: "indicador", in: espacoDoIndicador)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(EscalaAoTocar())
        .accessibilityLabel(item.titulo)
        .accessibilityAddTraits(selecionado ? [.isSelected] : [])
    }
}

#Preview {
    RaizView()
        .modelContainer(ContentorDeDados.emMemoria())
}

/// A Lumi ao lado da barra: a um toque de qualquer ecrã, e viva (pisca os
/// olhos, mexe o braço). Com a conversa aberta, ganha o anel dourado.
private struct BotaoDaLumi: View {
    let ativo: Bool
    let acao: () -> Void
    var aoAbrirDocumentos: () -> Void = {}
    var aoDigitalizar: () -> Void = {}

    var body: some View {
        Button(action: acao) {
            MascoteLumi(humor: .repouso, altura: 44)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ativo ? Tema.areia : Tema.superficie, in: Circle())
                .overlay {
                    Circle().strokeBorder(ativo ? AnyShapeStyle(Tema.ouro) : AnyShapeStyle(Tema.separador), lineWidth: ativo ? 1.5 : 1)
                }
                .sombraDeCartao()
                .contentShape(Circle())
        }
        .buttonStyle(EscalaAoTocar())
        // Manter o dedo: atalhos, sem passar pela conversa.
        .contextMenu {
            Button("Falar com a Lumi", systemImage: "bubble.left.and.text.bubble.right", action: acao)
            Button("Documentos", systemImage: "doc.text", action: aoAbrirDocumentos)
            Button("Digitalizar documento", systemImage: "doc.viewfinder", action: aoDigitalizar)
        }
        .accessibilityLabel("Lumi, a tua assistente")
        .accessibilityAddTraits(ativo ? [.isSelected] : [])
        .accessibilityHint("Mantém o dedo para mais opções")
    }
}

#Preview("Barra de separadores") {
    VStack {
        Spacer()
        BarraDeSeparadores(ativo: .resumo) { _ in }
    }
    .background(Tema.fundo)
}

/// A saída do ecrã de bloqueio: abre-se para a frente e desfoca-se, como
/// uma porta de vidro, enquanto a app se aproxima por trás.
private struct SaidaDoBloqueio: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(phase.isIdentity ? 1 : 1.12)
            .blur(radius: phase.isIdentity ? 0 : 14)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

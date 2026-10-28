import SwiftData
import SwiftUI
import UIKit

/// Navegação: a barra própria de cinco (Movimentos · Planear · Início ·
/// Descobrir · Perfil), com o Início ao centro — o Resumo e o Registar
/// juntos, com um seletor em cima — e a Lumi a flutuar por cima, no
/// canto. Os Documentos vivem no Perfil. Ícones nunca em preto puro.
struct RaizView: View {
    enum Separador: Hashable {
        case resumo, movimentos, registar, planear, descobrir, documentos, perfil, lumi
    }

    // A app abre logo no Registar — é a ação mais provável ao abrir a app.
    @State private var separador = Separador.registar
    /// O separador do TabView por baixo enquanto a Lumi está aberta.
    @State private var ultimoDaBarra: Separador = .registar
    /// Qual das duas metades do Início se viu por último.
    @State private var ultimoDoInicio: Separador = .registar
    /// Abrir a câmara de documentos assim que a folha aparecer.
    @State private var digitalizarAgora = false
    /// A Lumi encolhe-se para fora do caminho enquanto se desliza para baixo.
    @State private var presencaDaLumi = PresencaDaLumi()
    @State private var modoDeRegisto = ModoDeRegisto.texto
    @State private var pedidoDeEscuta = 0
    @State private var tecladoVisivel = false
    @State private var abrirRendimento = false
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
                        irPara(.perfil)
                    },
                    aoRegistar: { modo in
                        modoDeRegisto = modo
                        irPara(.registar)
                    },
                    aoPlanear: { irPara(.planear) },
                    aoAbrirDescobrir: { tema in
                        estadoDoDescobrir.temaPedido = tema
                        irPara(.descobrir)
                    }
                )
                .modifier(ConteudoDoInicio(ativo: .resumo, aoMudar: { irPara($0) }))
            }
            Tab(value: .movimentos) {
                MovimentosView()
                    .modifier(ConteudoDeSeparador())
            }
            Tab(value: .registar) {
                RegistarView(modo: $modoDeRegisto, pedidoDeEscuta: pedidoDeEscuta, ativo: separador == .registar)
                    .modifier(ConteudoDoInicio(ativo: .registar, aoMudar: { irPara($0) }))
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
        // Documentos, Perfil e Lumi ficam fora do TabView: com mais de cinco
        // separadores o iPhone mete os restantes num "Mais" automático.
        // Ficam por cima, com a mesma barra.
        .overlay {
            switch separador {
            case .documentos:
                NavigationStack {
                    DocumentosView(digitalizarAgora: $digitalizarAgora)
                }
                .modifier(ConteudoDeSeparador())
            case .perfil:
                DefinicoesView(abrirRendimento: $abrirRendimento)
                    .modifier(ConteudoDeSeparador())
            case .lumi:
                LumiView(emSeparador: true)
                    .modifier(ConteudoDeSeparador(comLumi: false))
                    .transition(.opacity)
            default:
                EmptyView()
            }
        }
        .environment(\.abrirDocumentos) { digitalizar in
            digitalizarAgora = digitalizar
            irPara(.documentos)
        }
        .environment(\.presencaDaLumi, presencaDaLumi)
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
        .overlay(alignment: .bottom) {
            // Com o teclado aberto a barra sai de cena, como a nativa, em
            // vez de subir e ficar colada por cima do teclado.
            if !tecladoVisivel {
                BarraDeSeparadores(ativo: separador, aoEscolher: { escolhido in
                    // O Início volta à metade em que se estava.
                    irPara(escolhido == .registar ? ultimoDoInicio : escolhido)
                })
                    .ignoresSafeArea(.keyboard)
                    .transition(.opacity)
            }
        }
        // A Lumi, por cima da barra, no canto. Fora da própria conversa e
        // com o teclado fechado.
        .overlay(alignment: .bottom) {
            if separador != .lumi && !tecladoVisivel {
                LumiFlutuante(
                    recolhida: presencaDaLumi.recolhida,
                    aoAbrir: { irPara(.lumi) },
                    aoAbrirDocumentos: {
                        digitalizarAgora = false
                        irPara(.documentos)
                    },
                    aoDigitalizar: {
                        digitalizarAgora = true
                        irPara(.documentos)
                    }
                )
                .padding(.bottom, BarraDeSeparadores.altura + 14)
                .ignoresSafeArea(.keyboard)
                .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35, bounce: 0.3), value: separador == .lumi)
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
                irPara(.perfil)
            case "plus": abrirPlus = true
            case "lumi": irPara(.lumi)
            case "documentos":
                digitalizarAgora = detalhe == "digitalizar"
                irPara(.documentos)
            default: irPara(.resumo)
            }
        }
    }

    private var selecao: Binding<Separador> {
        Binding(
            get: { [.lumi, .perfil, .documentos].contains(separador) ? ultimoDaBarra : separador },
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
        if ![.lumi, .perfil, .documentos].contains(novo) { ultimoDaBarra = novo }
        if [.resumo, .registar].contains(novo) { ultimoDoInicio = novo }
        separador = novo
    }

    private var mostrarBoasVindas: Binding<Bool> {
        Binding(
            get: { !viuBoasVindas },
            set: { if !$0 { viuBoasVindas = true } }
        )
    }
}

/// O Início: o Resumo e o Registar são dois ecrãs com um seletor por
/// cima, que salta entre eles sem mudar de separador na barra.
private struct ConteudoDoInicio: ViewModifier {
    let ativo: RaizView.Separador
    let aoMudar: (RaizView.Separador) -> Void

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                SeletorDoInicio(ativo: ativo, aoMudar: aoMudar)
                    .padding(.horizontal, Tema.margemDoEcra)
                    .padding(.top, 4)
                    .padding(.bottom, 6)
                    .background(Tema.fundo)
            }
            .modifier(ConteudoDeSeparador())
    }
}

/// Duas metades numa cápsula, com a escolhida em areia (como na barra).
private struct SeletorDoInicio: View {
    let ativo: RaizView.Separador
    let aoMudar: (RaizView.Separador) -> Void

    var body: some View {
        HStack(spacing: 0) {
            metade(String(localized: "Resumo"), .resumo)
            metade(String(localized: "Registar"), .registar)
        }
        .padding(4)
        .background(Tema.superficie, in: Capsule())
        .overlay(Capsule().strokeBorder(Tema.separador))
        .sensoryFeedback(.selection, trigger: ativo)
    }

    private func metade(_ titulo: String, _ separador: RaizView.Separador) -> some View {
        let escolhida = ativo == separador
        return Button { aoMudar(separador) } label: {
            Text(titulo)
                .font(Tema.fonte(15, .semibold))
                .foregroundStyle(escolhida ? Tema.castanho : Tema.tintaSuave)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background { if escolhida { Capsule().fill(Tema.areia) } }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(escolhida ? .isSelected : [])
    }
}

/// O que cada ecrã de separador precisa: esconder a barra do sistema,
/// reservar espaço para a barra própria. A troca é instantânea, como nas
/// apps do sistema: animar a chegada do ecrã inteiro só atrasava o conteúdo.
private struct ConteudoDeSeparador: ViewModifier {
    /// Na conversa a Lumi não flutua: o compositor fica logo acima da barra.
    var comLumi = true

    func body(content: Content) -> some View {
        content
            .toolbarVisibility(.hidden, for: .tabBar)
            // O conteúdo com scroll acaba acima da barra e da Lumi, para o
            // último valor nunca ficar escondido por trás dela.
            .safeAreaPadding(.bottom, BarraDeSeparadores.altura + (comLumi ? LumiFlutuante.lado + 8 : 4))
            .recolheALumi()
    }
}

/// A barra de separadores da Lume, opaca, com a sombra dos cartões, a toda
/// a largura. Os itens têm a mesma largura; o ativo tem um fundo areia com
/// o ícone dourado. A Lumi flutua por cima, no canto (`LumiFlutuante`).
struct BarraDeSeparadores: View {
    /// Altura da cápsula, sem contar a margem inferior.
    static let altura: CGFloat = 62

    let ativo: RaizView.Separador
    let aoEscolher: (RaizView.Separador) -> Void

    @Namespace private var espacoDoIndicador

    private struct Item {
        let separador: RaizView.Separador
        let titulo: String
        let simbolo: String
    }

    private var itens: [Item] {
        // O Início junta o Resumo e o Registar; o item usa `.registar`
        // e a RaizView leva à metade vista por último.
        let inicio = Item(separador: .registar, titulo: String(localized: "Início"), simbolo: "house.fill")
        let movimentos = Item(separador: .movimentos, titulo: String(localized: "Movimentos"), simbolo: "list.bullet")
        let planear = Item(separador: .planear, titulo: String(localized: "Planear"), simbolo: "creditcard")
        let descobrir = Item(separador: .descobrir, titulo: String(localized: "Descobrir"), simbolo: "sparkle.magnifyingglass")
        let perfil = Item(separador: .perfil, titulo: String(localized: "Perfil"), simbolo: "person")
        // Cinco, dois de cada lado: o Início fica mesmo ao centro.
        return [movimentos, planear, inicio, descobrir, perfil]
    }

    var body: some View {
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
        .padding(.horizontal, 16)
        .animation(.snappy(duration: 0.25), value: ativo)
    }

    private func botao(_ item: Item) -> some View {
        let eInicio = item.separador == .registar
        let selecionado = eInicio ? [.resumo, .registar].contains(ativo) : item.separador == ativo
        return Button {
            aoEscolher(item.separador)
        } label: {
            // Só o ícone, sem o nome por baixo — ela quis a barra mais limpa.
            Group {
                if eInicio {
                    // A casa em ouro polido, como os ícones dourados.
                    // Maior que os outros: é o centro da app.
                    IconeDourado(simbolo: "house.fill", lado: 44)
                        .shadow(color: Tema.sombraDoOuro.opacity(0.3), radius: 3, y: 1.5)
                } else {
                    // O ativo com o dourado do texto; os outros em cinzento.
                    // Ao escolher, o ícone dá um pequeno salto.
                    Image(systemName: selecionado && item.separador == .perfil ? "person.fill" : item.simbolo)
                        .font(.system(size: 20, weight: .medium))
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
                        .padding(.horizontal, 2)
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

/// A Lumi a flutuar por cima da barra, no canto: viva (olha à volta, salta,
/// acena), arrasta-se para o outro canto e encolhe-se para fora do caminho
/// enquanto se desliza para baixo. Tocar abre a conversa; manter o dedo
/// dá os atalhos dos documentos.
struct LumiFlutuante: View {
    static let lado: CGFloat = 50

    var recolhida = false
    let aoAbrir: () -> Void
    var aoAbrirDocumentos: () -> Void = {}
    var aoDigitalizar: () -> Void = {}

    @AppStorage("lumiAEsquerda") private var aEsquerda = false
    @State private var arrasto = CGSize.zero
    @State private var aArrastar = false
    @State private var celebrar = 0

    var body: some View {
        HStack {
            if !aEsquerda { Spacer(minLength: 0) }
            bolha
            if aEsquerda { Spacer(minLength: 0) }
        }
        .padding(.horizontal, 22)
        .animation(.spring(duration: 0.45, bounce: 0.3), value: aEsquerda)
        .onReceive(NotificationCenter.default.publisher(for: .lumiCelebra)) { _ in celebrar += 1 }
    }

    /// Inclina-se para o lado para onde é arrastada (até 25°).
    private var inclinacao: Double {
        Double(max(-25, min(25, arrasto.width / 6)))
    }

    private var escondida: Bool { recolhida && !aArrastar }

    /// A bola dourada: respira e brilha sozinha; inclina-se ao ser
    /// arrastada, cresce ao levantar e dá um pulo quando algo corre bem.
    private var lumi: some View {
        SeloDaLumi(lado: Self.lado, estado: aArrastar ? .atento : .repouso, celebrar: celebrar)
            .contentShape(RoundedRectangle(cornerRadius: Self.lado * 0.25, style: .continuous))
            .scaleEffect(aArrastar ? 1.1 : 1)
            .rotationEffect(.degrees(inclinacao))
            .animation(.spring(duration: 0.3, bounce: 0.4), value: aArrastar)
            .animation(.interactiveSpring, value: inclinacao)
    }

    private var bolha: some View {
        lumi
        // Ao deslizar para baixo encolhe para o canto; volta ao parar.
        .scaleEffect(escondida ? 0.01 : 1, anchor: .bottom)
        .opacity(escondida ? 0 : 1)
        .animation(.spring(duration: 0.35, bounce: 0.25), value: recolhida)
        .offset(arrasto)
        .onTapGesture(perform: aoAbrir)
        .gesture(arrastar)
        .modifier(MenuEAcessibilidadeDaLumi(aoAbrir: aoAbrir, aoAbrirDocumentos: aoAbrirDocumentos, aoDigitalizar: aoDigitalizar))
    }

    private var arrastar: some Gesture {
        DragGesture(minimumDistance: 8)
                .onChanged { valor in
                    if !aArrastar { aArrastar = true }
                    arrasto = valor.translation
                }
                .onEnded { valor in
                    // Atirada ou largada para o outro lado: muda de canto.
                    let fim = valor.predictedEndTranslation.width
                    if !aEsquerda && fim < -120 { aEsquerda = true }
                    if aEsquerda && fim > 120 { aEsquerda = false }
                    withAnimation(.spring(duration: 0.5, bounce: 0.35)) { arrasto = .zero }
                    aArrastar = false
                }
    }
}

private struct MenuEAcessibilidadeDaLumi: ViewModifier {
    let aoAbrir: () -> Void
    let aoAbrirDocumentos: () -> Void
    let aoDigitalizar: () -> Void

    func body(content: Content) -> some View {
        content
        .contextMenu {
            Button("Falar com a Lumi", systemImage: "bubble.left.and.text.bubble.right", action: aoAbrir)
            Button("Documentos", systemImage: "doc.text", action: aoAbrirDocumentos)
            Button("Digitalizar documento", systemImage: "doc.viewfinder", action: aoDigitalizar)
        }
        .accessibilityElement()
        .accessibilityLabel("Lumi, a tua assistente")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Toca para falar com a Lumi. Arrasta para a mudar de canto.")
        .accessibilityAction { aoAbrir() }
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

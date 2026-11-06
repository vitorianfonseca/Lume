import SwiftData
import SwiftUI
import UIKit

/// Navegação: a barra própria de cinco (Movimentos · Planear · Início ·
/// Descobrir · Perfil), com o Início ao centro — o Resumo e o Registar
/// juntos, com um seletor em cima. A Lumi abre-se a puxar qualquer ecrã
/// para baixo, além do normal. Os Documentos vivem no Perfil. Ícones nunca em preto puro.
struct RaizView: View {
    enum Separador: Hashable {
        case resumo, movimentos, registar, planear, descobrir, documentos, perfil, lumi
    }

    // A app abre no Início, no Resumo.
    @State private var separador = Separador.resumo
    /// O separador do TabView por baixo enquanto a Lumi está aberta.
    @State private var ultimoDaBarra: Separador = .resumo
    /// Qual das duas metades do Início se viu por último.
    @State private var ultimoDoInicio: Separador = .resumo
    /// Abrir a câmara de documentos assim que a folha aparecer.
    @State private var digitalizarAgora = false
    /// A Lumi encolhe-se para fora do caminho enquanto se desliza para baixo.
    @State private var presencaDaLumi = PresencaDaLumi()
    @State private var modoDeRegisto = ModoDeRegisto.texto
    @State private var pedidoDeEscuta = 0
    @State private var tecladoVisivel = false
    @State private var abrirRendimento = false
    @State private var abrirPlus = false
    @State private var movimentoPedido: UUID?
    @State private var registadoPeloWidget: Transacao?
    @State private var abrirImportacao = false
    @State private var abrirGuiaDoApplePay = false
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
                MovimentosView(movimentoPedido: $movimentoPedido)
                    .modifier(ConteudoDeSeparador())
            }
            Tab(value: .registar) {
                RegistarView(modo: $modoDeRegisto, pedidoDeEscuta: pedidoDeEscuta, ativo: separador == .registar, registadoDeFora: $registadoPeloWidget)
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
        .sheet(isPresented: $abrirImportacao) { ImportarExtratoView() }
        .sheet(isPresented: $abrirGuiaDoApplePay) { GuiaDoApplePayFolha() }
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
        .animation(.spring(duration: 0.35, bounce: 0.3), value: separador == .lumi)
        .onAppear { presencaDaLumi.aoAbrir = { irPara(.lumi) } }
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
        // As boas-vindas por cima de tudo desde o primeiro fotograma (numa
        // folha, via-se o Resumo antes de ela subir). No fim dissolvem-se
        // na direção de quem vê e a app assenta por baixo.
        .scaleEffect(viuBoasVindas || reduzirMovimento ? 1 : 0.94)
        .overlay {
            if !viuBoasVindas {
                BoasVindasView {
                    withAnimation(.smooth(duration: 0.6)) { viuBoasVindas = true }
                }
                .transition(reduzirMovimento ? .opacity : AnyTransition(Revelacao(desfoque: 18, escala: 1.06)))
            }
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
    /// lume://movimentos, lume://planear, lume://descobrir, lume://plus, lume://lumi, lume://resumo,
    /// lume://importar (extrato do banco), lume://applepay (guia do registo automático).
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
            // lume://habitual?chave=…: uma compra habitual tocada no widget.
            case "habitual":
                let chave = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first { $0.name == "chave" }?.value
                if let chave, let transacao = RegistoDeHabituais.registar(chave: chave, em: contexto) {
                    registadoPeloWidget = transacao
                }
                modoDeRegisto = .texto
                irPara(.registar)
            case "movimentos": irPara(.movimentos)
            // lume://movimento/<id>: "Mudar categoria" numa notificação.
            case "movimento":
                movimentoPedido = detalhe.flatMap(UUID.init(uuidString:))
                irPara(.movimentos)
            case "planear": irPara(.planear)
            case "descobrir":
                estadoDoDescobrir.temaPedido = detalhe.flatMap(TemaDoDescobrir.init(rawValue:))
                irPara(.descobrir)
            case "perfil":
                irPara(.perfil)
            case "plus": abrirPlus = true
            case "importar":
                irPara(.movimentos)
                abrirImportacao = true
            case "applepay": abrirGuiaDoApplePay = true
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
}

/// O Início: o Resumo e o Registar são dois ecrãs com um seletor por
/// cima, que salta entre eles sem mudar de separador na barra.
private struct ConteudoDoInicio: ViewModifier {
    let ativo: RaizView.Separador
    let aoMudar: (RaizView.Separador) -> Void

    func body(content: Content) -> some View {
        content
            .environment(\.seletorDoInicio, AnyView(SeletorDoInicio(ativo: ativo, aoMudar: aoMudar)))
            .modifier(ConteudoDeSeparador())
    }
}

/// O mesmo seletor segmentado do Planear.
private struct SeletorDoInicio: View {
    let ativo: RaizView.Separador
    let aoMudar: (RaizView.Separador) -> Void

    var body: some View {
        SeletorSegmentado(
            opcoes: [RaizView.Separador.resumo, .registar],
            escolhida: Binding(get: { ativo }, set: { aoMudar($0) }),
            titulo: { $0 == .resumo ? String(localized: "Resumo") : String(localized: "Registar") }
        )
    }
}

/// O que cada ecrã de separador precisa: esconder a barra do sistema,
/// reservar espaço para a barra própria. A troca é instantânea, como nas
/// apps do sistema: animar a chegada do ecrã inteiro só atrasava o conteúdo.
private struct ConteudoDeSeparador: ViewModifier {
    /// Na própria conversa, puxar para baixo não volta a abrir a Lumi.
    var comLumi = true

    func body(content: Content) -> some View {
        let base = content
            .toolbarVisibility(.hidden, for: .tabBar)
            // O conteúdo com scroll acaba acima da barra, para o último
            // valor nunca ficar escondido por trás dela.
            .safeAreaPadding(.bottom, BarraDeSeparadores.altura + 8)
            // O que sobe para trás da hora e da bateria desfoca-se, como
            // nas apps da Apple, em vez de se sobrepor.
            .scrollEdgeEffectStyle(.soft, for: .top)
        if comLumi { base.puxarParaALumi() } else { base }
    }
}

/// A barra de separadores da Lume, em vidro (Liquid Glass): o conteúdo
/// passa por baixo, desfocado. Os itens têm a mesma largura; o ativo tem
/// um comprimido areia com o ícone dourado.
struct BarraDeSeparadores: View {
    /// Altura da cápsula, sem contar a margem inferior.
    static let altura: CGFloat = 62

    let ativo: RaizView.Separador
    let aoEscolher: (RaizView.Separador) -> Void

    private struct Item {
        let separador: RaizView.Separador
        let titulo: String
        let simbolo: String
    }

    private var itens: [Item] {
        // O Início junta o Resumo e o Registar; o item usa `.registar`
        // e a RaizView leva à metade vista por último.
        let inicio = Item(separador: .registar, titulo: String(localized: "Início"), simbolo: "plus")
        let movimentos = Item(separador: .movimentos, titulo: String(localized: "Movimentos"), simbolo: "list.bullet")
        let planear = Item(separador: .planear, titulo: String(localized: "Planear"), simbolo: "creditcard")
        let descobrir = Item(separador: .descobrir, titulo: String(localized: "Descobrir"), simbolo: "sparkle.magnifyingglass")
        let perfil = Item(separador: .perfil, titulo: String(localized: "Perfil"), simbolo: "person")
        // Cinco, dois de cada lado: o Início fica mesmo ao centro.
        return [movimentos, planear, inicio, descobrir, perfil]
    }

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 0) {
                ForEach(itens, id: \.separador) { item in
                    botao(item)
                }
            }
            .padding(5)
            .frame(height: Self.altura)
            .glassEffect(.regular, in: Capsule())
        }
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
            // O escolhido sobe um pouco e cresce, com uma mola — igual para
            // todos, "+" incluído.
            Group {
                if eInicio {
                    // O "+" em ouro, como os outros ícones realistas.
                    // Maior que os outros: é o centro da app.
                    Image("IconeMais")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                        .shadow(color: Tema.sombraDoOuro.opacity(0.3), radius: 3, y: 1.5)
                        .accessibilityHidden(true)
                } else {
                    // O ativo com o dourado do texto; os outros em cinzento.
                    Image(systemName: selecionado && item.separador == .perfil ? "person.fill" : item.simbolo)
                        .font(.system(size: 20, weight: selecionado ? .semibold : .medium))
                        .foregroundStyle(selecionado ? Tema.ouro : AnyShapeStyle(Tema.tintaSuave))
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .scaleEffect(selecionado ? 1.12 : 1)
            .offset(y: selecionado ? -1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: selecionado)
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

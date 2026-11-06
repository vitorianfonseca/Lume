import SwiftUI
import SwiftData
import UserNotifications

@main
struct LumeApp: App {
    let contentor: ModelContainer
    /// O tema escolhido no Perfil. Trocar de tema reconstrói a interface
    /// (pelo `.id`), porque as cores do `Tema` não são observáveis.
    @AppStorage(Paleta.chave) private var paletaEscolhida = Paleta.padrao.id
    @AppStorage(ModoDeAparencia.chave) private var modo = ModoDeAparencia.automatico
    @Environment(\.scenePhase) private var fase
    @State private var loja = LojaDaLume.partilhada

    /// Os temas escuros são sempre escuros; os outros seguem o modo escolhido.
    private var esquema: ColorScheme? {
        Paleta.com(id: paletaEscolhida).sempreEscura ? .dark : modo.esquema
    }

    init() {
        contentor = ContentorDeDados.producao()
        // O widget corre noutro processo: deixa-lhe a fonte da marca.
        PartilhaComWidget.partilharFonte()
        CofreDeChaves.protegerOsAntigos()
        UNUserNotificationCenter.current().delegate = GestorDeNotificacoes.partilhado
        NotificadorDePagamentos.registarCategorias()
        #if DEBUG && targetEnvironment(simulator)
        // Só no simulador: semeia dados de exemplo na primeira execução para
        // a app não abrir vazia. Num iPhone a sério (mesmo em Debug, pelo
        // Xcode) a app abre sempre limpa.
        DadosDeExemplo.semearSeVazio(em: contentor.mainContext)
        // Arrancar com "-dadosDeTeste" troca tudo por dados de teste frescos.
        if CommandLine.arguments.contains("-dadosDeTeste") {
            DadosDeExemplo.recarregar(em: contentor.mainContext)
        }
        // "-reverBoasVindas": volta a mostrar as boas-vindas, e deixa-as
        // fechar no fim (o "-viuBoasVindas NO" prende-as abertas).
        if CommandLine.arguments.contains("-reverBoasVindas") {
            UserDefaults.standard.set(false, forKey: "viuBoasVindas")
        }
        #endif
        // Uma instalação nova começa só com as categorias base.
        CategoriasIniciais.criarSeVazio(em: contentor.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            RaizView()
                .id(paletaEscolhida)
                .preferredColorScheme(esquema)
                .task { await loja.comecar() }
                // Uma assinatura que expira com a app aberta não avisa:
                // relê-se ao voltar à app.
                .onChange(of: fase) { _, nova in
                    if nova == .active {
                        Task { await loja.atualizarComprados() }
                        // A sessão com a Apple pode ter sido retirada nas Definições.
                        Task { await SessaoApple.partilhada.verificar() }
                    }
                }
                // Sem o Plus, um tema pago volta ao de origem — mas só depois
                // de se saber mesmo o que a conta comprou.
                .onChange(of: loja.comprasLidas && !loja.temPlus, initial: true) { _, semPlus in
                    if semPlus && LumePlus.temaPrecisaDePlus(paletaEscolhida) {
                        paletaEscolhida = Paleta.padrao.id
                    }
                }
        }
        .modelContainer(contentor)
    }
}

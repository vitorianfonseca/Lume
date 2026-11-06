import SwiftData
import SwiftUI

/// O ecrã Resumo: um só herói (quanto podes gastar por dia), a conta do mês
/// à vista (disponível + gasto + reservado = rendimento), ações rápidas de
/// registo, limites e últimos movimentos. Os números são os mesmos do
/// Planear e do widget — saem todos do `CalculadoraDoDia.Dia`.
struct HojeView: View {
    @Environment(\.modelContext) private var contexto
    @Query(sort: \Transacao.data, order: .reverse) private var transacoes: [Transacao]
    @Query(sort: \Recorrente.diaDoMes) private var recorrentes: [Recorrente]
    @Query private var definicoes: [DefinicoesDoMes]
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @AppStorage("esconderValoresNoWidget") private var esconderValoresNoWidget = false
    @AppStorage(NotificadorDoDia.chaveDaPreferencia) private var avisoDiario = true
    @AppStorage("recebeuPagamentoApplePay") private var recebeuPagamentoApplePay = false
    @AppStorage("dispensouGuiaDoApplePay") private var dispensouGuiaDoApplePay = false
    @AppStorage(RegistarAlertaIntent.chaveDoPrimeiro) private var recebeuAlertaDoBanco = false
    @State private var abrirGuiaDoApplePay = false
    @Environment(\.scenePhase) private var fase

    /// Injetados pela RaizView: navegação entre separadores.
    var aoVerTudo: () -> Void = {}
    var aoDefinirRendimento: () -> Void = {}
    var aoRegistar: (ModoDeRegisto) -> Void = { _ in }
    var aoPlanear: () -> Void = {}
    var aoAbrirPerfil: () -> Void = {}
    var aoAbrirDescobrir: (TemaDoDescobrir) -> Void = { _ in }
    @AppStorage("nomeDePerfil") private var nomeDePerfil = DefinicoesView.nomePorOmissao
    @AppStorage("fotoDePerfil") private var fotoDePerfilData = Data()

    @State private var viewModel = HojeViewModel()
    @Environment(EstadoDoDescobrir.self) private var descobrir
    @Environment(\.accessibilityReduceMotion) private var reduzirMovimento
    /// Resumo | Registar, por baixo do título (como no Planear).
    @Environment(\.seletorDoInicio) private var seletorDoInicio
    @State private var transacaoEmEdicao: Transacao?
    /// Conta as gravações e as eliminações feitas aqui, para a vibração.
    @State private var guardadosAqui = 0
    @State private var eliminadosAqui = 0

    private var resultado: CalculadoraDoDia.Resultado {
        viewModel.resultadoDoDia(
            transacoes: transacoes,
            recorrentes: recorrentes,
            definicoes: definicoes
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Tema.Espaco.entreSeccoes) {
                cabecalho
                    .entrada(0)
                cartaoDoMes
                    .entrada(1)
                notaDoRitmo
                    .entrada(2)
                paraTi
                    .entrada(3)
                primeirosPassos
                    .entrada(4)
                registoSemEscrever
                    .entrada(4)
                limites
                    .entrada(5)
                ultimosMovimentos
                    .entrada(6)
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, Tema.Espaco.fundoDoEcra)
        }
        .background(Tema.fundo)
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: resultado)
        .animation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento), value: transacoes.count)
        .onAppear { publicarParaOWidget() }
        .onChange(of: resultado) { publicarParaOWidget() }
        // Para refletir de imediato quem muda "Esconder valores" no Perfil
        // e volta ao Resumo, sem esperar por um movimento novo.
        .onChange(of: esconderValoresNoWidget) { publicarParaOWidget() }
        .onChange(of: avisoDiario) { publicarParaOWidget() }
        // Ao voltar à app (um dia novo, ou depois de autorizar as notificações).
        .onChange(of: fase) { if fase == .active { publicarParaOWidget() } }
        .sheet(item: $transacaoEmEdicao) { transacao in
            CartaoDeConfirmacaoView(
                proposta: PropostaDeTransacao(de: transacao),
                categorias: categorias,
                titulo: String(localized: "EDITAR MOVIMENTO"),
                textoDeConfirmacao: String(localized: "Guardar"),
                aoConfirmar: { proposta in
                    transacao.aplicar(proposta, categorias: categorias)
                    try? contexto.save()
                    guardadosAqui += 1
                    transacaoEmEdicao = nil
                },
                aoCancelar: { transacaoEmEdicao = nil },
                aoEliminar: {
                    transacaoEmEdicao = nil
                    eliminadosAqui += 1
                    withAnimation(Tema.Movimento.ou(Tema.Movimento.mola, reduzir: reduzirMovimento)) {
                        contexto.delete(transacao)
                        try? contexto.save()
                    }
                },
                conta: transacao.conta,
                aoEscolherConta: { transacao.conta = $0 }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.success, trigger: guardadosAqui)
        .sensoryFeedback(.impact(weight: .medium), trigger: eliminadosAqui)
    }

    // MARK: - Cabeçalho

    private var dataDoCabecalho: String {
        let localidade = FormatadorDeMoeda.localidade
        let semana = Date.now.formatted(.dateTime.weekday(.wide).locale(localidade))
        let dia = Date.now.formatted(.dateTime.day().locale(localidade))
        let mes = Date.now.formatted(.dateTime.month(.wide).locale(localidade))
        return String(localized: "\(semana), \(dia) \(mes)", comment: "Data no cabeçalho do Resumo: dia da semana, dia, mês").uppercased(with: localidade)
    }

    private var cabecalho: some View {
        // "QUINTA-FEIRA, 24 SETEMBRO", sem "de". A data só aparece aqui —
        // o cartão já não repete o mês. O Perfil está na barra; aqui fica
        // a marca da Lume, só neste ecrã.
        VStack(alignment: .leading, spacing: 12) {
            CabecalhoDeEcra(legenda: dataDoCabecalho, titulo: "O teu mês", mostrarMarca: true)
            seletorDoInicio
        }
    }

    /// O widget do ecrã inicial mostra os mesmos números — publicados aqui.
    /// O aviso das 8h também: reagenda-se sempre que o número muda.
    private func publicarParaOWidget() {
        let calculado: CalculadoraDoDia.Dia? = if case .calculado(let dia) = resultado { dia } else { nil }
        let esconder = esconderValoresNoWidget
        Task { await NotificadorDoDia.agendar(calculado, esconderValores: esconder) }
        guard let dia = calculado else { return }
        PartilhaComWidget.publicar(PartilhaComWidget.retrato(
            dia: dia,
            transacoes: transacoes,
            categorias: categorias,
            rendimento: rendimentoDoMes,
            valoresEscondidos: esconderValoresNoWidget
        ))
    }

    // MARK: - Para ti

    /// Até três avisos do Descobrir: prazos perto, direitos novos e dinheiro
    /// que pode estar à espera. Sem nada para dizer, não aparece.
    @ViewBuilder
    private var paraTi: some View {
        if !descobrir.paraTi.isEmpty {
            VStack(alignment: .leading, spacing: Tema.Espaco.tituloAoConteudo) {
                TituloDeSeccao(titulo: "Para ti")
                VStack(spacing: 0) {
                    ForEach(Array(descobrir.paraTi.enumerated()), id: \.element.id) { indice, aviso in
                        if indice > 0 {
                            Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 62)
                        }
                        Button { aoAbrirDescobrir(aviso.destino) } label: {
                            LinhaParaTi(aviso: aviso)
                        }
                        .buttonStyle(EscalaAoTocar())
                    }
                }
                .padding(.vertical, 4)
                .cartao()
            }
        }
    }

    // MARK: - Cartão do mês

    private var rendimentoDoMes: Decimal {
        let calendario = Calendar.current
        let ano = calendario.component(.year, from: .now)
        let mes = calendario.component(.month, from: .now)
        return definicoes.first { $0.ano == ano && $0.mes == mes }?.rendimentoEsperado ?? .zero
    }

    private var diaAtual: Int { Calendar.current.component(.day, from: .now) }
    private var diasNoMes: Int { Calendar.current.range(of: .day, in: .month, for: .now)?.count ?? 30 }

    @ViewBuilder
    private var cartaoDoMes: some View {
        VStack(alignment: .leading, spacing: 14) {
            if case .calculado(let dia) = resultado {
                numeroDoDia(dia)

                Rectangle()
                    .fill(Tema.separador)
                    .frame(height: 1)

                // O gráfico "Ritmo do mês" saiu (ela não via o valor dele):
                // a marca do ideal na barra e o cartão "No ritmo" já dizem
                // o mesmo, cada um num só sítio.
                contaDoMes(dia)
            } else {
                NumeroDiarioView(resultado: resultado, aoDefinirRendimento: aoDefinirRendimento)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        // Nos temas com destaque escuro (Noite, Esmeralda…), o cartão do mês
        // usa as cores escuras da paleta: fundo profundo, números claros.
        .environment(\.colorScheme, Tema.paleta.cartaoPrincipalEscuro ? .dark : esquema)
    }

    @Environment(\.colorScheme) private var esquema

    /// O herói: o que podes gastar hoje (com o que sobrou dos dias
    /// anteriores), com uma barra
    /// larga da percentagem usada — era um anel pequeno, mas deixava sempre
    /// um vazio de um dos lados; a barra ocupa o espaço que sobra em vez de
    /// o deixar em branco.
    private func numeroDoDia(_ dia: CalculadoraDoDia.Dia) -> some View {
        let dias = dia.sobraDeDiasAnteriores > .zero
            ? String(localized: "+\(FormatadorDeMoeda.texto(dia.sobraDeDiasAnteriores)) que não gastaste")
            : dia.diasRestantes == 1 ? String(localized: "último dia do mês") : String(localized: "faltam \(dia.diasRestantes) dias")
        let legenda = dia.disponivelAgora < .zero ? String(localized: "ACIMA DO ORÇAMENTO DO MÊS")
            : dia.porDia < .zero ? String(localized: "PASSASTE O DE HOJE")
            : String(localized: "PODES GASTAR HOJE")
        let fracao = fracaoDoRendimento(dia)
        return HStack(alignment: .center, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                // O rótulo vem primeiro e em dourado — o número grande, por
                // si só, podia confundir-se com "Ainda disponível" ou "Já
                // gastaste" no cartão por baixo (ela achou que não se
                // destacava o suficiente como "o" número do ecrã).
                Text(legenda)
                    .font(Tema.fonte(11, .semibold))
                    .foregroundStyle(Tema.ouro)
                ValorEmEuros(valor: dia.porDia, tamanho: 48)
                Text(dias)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .fixedSize()

            // A única barra do cartão: o rendimento já gasto, com o traço do
            // ideal até hoje (barra à frente do traço = acima do ritmo).
            // Havia uma segunda barra igual mais abaixo — saiu.
            VStack(alignment: .trailing, spacing: 8) {
                Text("\(Int((fracao * 100).rounded()))% usado")
                    .font(Tema.fonte(12, .medium))
                    .foregroundStyle(Tema.tintaSuave)
                    .numeroAnimado(fracao)
                BarraDeProgresso(fracao: fracao, altura: 8, marcador: fracaoDoTempo)
                    .accessibilityLabel("Rendimento já gasto")
                legendaDoMarcador
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// A fração do mês já passada — onde fica o traço do ideal.
    private var fracaoDoTempo: Double { Double(diaAtual) / Double(diasNoMes) }

    /// Explica o traço da barra, que sozinho não se percebia.
    private var legendaDoMarcador: some View {
        HStack(spacing: 4) {
            Capsule()
                .fill(Tema.tinta.opacity(0.55))
                .frame(width: 2, height: 10)
            Text("ideal até hoje")
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .accessibilityHidden(true)
    }

    /// O cartão do ritmo: o estado como título, a distância ao ideal e o
    /// objeto 3D a sair por cima — num cartão próprio em verde-oliva, separado do cartão principal (ela quer esta
    /// parte "fora desse cartão", como um destaque à parte).
    @ViewBuilder
    private var notaDoRitmo: some View {
        if case .calculado(let dia) = resultado {
            let noRitmo = dentroDoLimite(dia)
            // Uma ideia só: a distância ao ideal até hoje. O gasto e o
            // traço do ideal já estão no cartão do mês, não se repetem.
            let ideal = dia.idealAteHoje(dia: diaAtual, diasNoMes: diasNoMes)
            let distancia = FormatadorDeMoeda.texto(abs(dia.gastoVariavel - ideal))
            let semGastos = dia.gastoVariavel == .zero
            // O estado é o título; a distância ao ideal é a linha de dados.
            let titulo = semGastos
                ? String(localized: "Ainda sem gastos")
                : noRitmo ? String(localized: "No ritmo") : String(localized: "Acima do ritmo")
            let linha = semGastos
                ? String(localized: "O ritmo começa no 1.º gasto.")
                : noRitmo
                    ? String(localized: "\(distancia) abaixo do ideal até hoje")
                    : String(localized: "\(distancia) acima do ideal até hoje")
            VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    // Sem verde (no escuro ela não gosta): tinta no ritmo,
                    // rosa empoeirado acima dele.
                    Text(titulo)
                        .font(Tema.fonte(21, .semibold))
                        .foregroundStyle(noRitmo ? Tema.tinta : Tema.aviso)
                        .contentTransition(.opacity)
                    Text(linha)
                        .font(Tema.fonte(14))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                // Maior e a sair por cima do cartão: o objeto é o destaque.
                Image(noRitmo ? Ilustracao.Tipo.frasco.imagem : Ilustracao.Tipo.graficos.imagem)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 86, height: 100)
                    .shadow(color: .black.opacity(0.16), radius: 8, y: 6)
                    .padding(.vertical, -18)
                    .offset(y: -10)
                    .accessibilityHidden(true)
            }
            // Etiquetas brancas com os números por trás do ritmo, como os
            // exemplos do Registar: o título deixa de ficar sozinho.
            FilaDeChips {
                etiqueta(String(localized: "Ideal até hoje"), FormatadorDeMoeda.texto(ideal))
                if !semGastos {
                    etiqueta(String(localized: "Dia a dia"), FormatadorDeMoeda.texto(dia.gastoVariavel))
                }
            }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .cartaoCafe()
            .padding(.top, 8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(titulo). \(linha). \(String(localized: "Ideal até hoje")) \(FormatadorDeMoeda.texto(ideal)).")
        }
    }

    /// Uma etiqueta branca do cartão do ritmo: "Ideal até hoje 96,67 €".
    private func etiqueta(_ rotulo: String, _ valor: String) -> some View {
        HStack(spacing: 5) {
            Text(rotulo)
                .foregroundStyle(Tema.tintaSuave)
            Text(valor)
                .foregroundStyle(Tema.tinta)
                .monospacedDigit()
        }
        .font(Tema.fonte(13, .medium))
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(Tema.superficie, in: Capsule())
    }

    /// A conta à vista: disponível e gasto lado a lado e, por baixo, o que
    /// está reservado.
    private func contaDoMes(_ dia: CalculadoraDoDia.Dia) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Duas metades iguais, separadas por um fio vertical que acompanha
            // a altura do texto (sem alturas fixas, para o Dynamic Type).
            HStack(spacing: 0) {
                coluna(String(localized: "Ainda disponível"), valor: dia.disponivelAgora)
                Rectangle()
                    .fill(Tema.separador)
                    .frame(width: 1)
                coluna(String(localized: "Já gastaste"), valor: dia.gastoDoMes)
                    .padding(.leading, 16)
            }
            .fixedSize(horizontal: false, vertical: true)

            if dia.reservado > .zero {
                Text("Reservado \(FormatadorDeMoeda.texto(dia.reservado)) · contas fixas e poupança")
                    .font(Tema.fonte(11))
                    .monospacedDigit()
                    .foregroundStyle(Tema.tintaSuave)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func coluna(_ titulo: String, valor: Decimal) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titulo)
                .font(Tema.fonte(11))
                .foregroundStyle(Tema.tintaSuave)
            // Mais discretos do que o número do topo — este cartão só tem
            // um herói, estes são contexto de apoio.
            ValorEmEuros(valor: valor, tamanho: 19, peso: .medium)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func fracaoDoRendimento(_ dia: CalculadoraDoDia.Dia) -> Double {
        guard rendimentoDoMes > .zero else { return 0 }
        return (dia.gastoDoMes as NSDecimalNumber).doubleValue
            / (rendimentoDoMes as NSDecimalNumber).doubleValue
    }

    // MARK: - Ritmo do mês

    /// Dentro do limite = gasto variável abaixo do ritmo ideal (a mesma regra do widget).
    private func dentroDoLimite(_ dia: CalculadoraDoDia.Dia) -> Bool {
        dia.noRitmo(dia: diaAtual, diasNoMes: diasNoMes)
    }

    // MARK: - Primeiros passos

    private var temRendimento: Bool {
        if case .calculado = resultado { return true }
        return false
    }

    private var temLimites: Bool {
        categorias.contains { ($0.limite(em: .now) ?? .zero) > .zero }
    }

    private var temRegisto: Bool { !transacoes.isEmpty }

    private var primeirosPassosFeitos: Bool { temRendimento && temLimites && temRegisto }

    /// Um mini-onboarding enquanto falta algum dos três passos: cada um
    /// mostra o estado real e leva ao sítio certo.
    @ViewBuilder
    private var primeirosPassos: some View {
        if !primeirosPassosFeitos {
            let feitos = [temRendimento, temLimites, temRegisto].filter { $0 }.count
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Primeiros passos")
                        .font(Tema.fonte(17, .semibold))
                        .foregroundStyle(Tema.tinta)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text("\(feitos) de 3")
                        .font(Tema.fonte(12, .medium))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tintaSuave)
                }
                VStack(spacing: 0) {
                    passo(1, String(localized: "Definir rendimento"), String(localized: "Quanto esperas receber este mês."), feito: temRendimento, acao: aoDefinirRendimento)
                    Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 52)
                    passo(2, String(localized: "Criar limites"), String(localized: "Um teto por categoria, como o supermercado."), feito: temLimites, acao: aoPlanear)
                    Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 52)
                    passo(3, String(localized: "Primeiro registo"), String(localized: "Escreve, fala ou fotografa um talão."), feito: temRegisto) { aoRegistar(.texto) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .cartao(raio: 20)
            }
        }
    }

    /// Depois do primeiro registo, enquanto o Apple Pay não estiver ligado:
    /// é o que mais poupa trabalho, por isso merece um lugar no Resumo.
    @ViewBuilder
    private var registoSemEscrever: some View {
        if temRegisto, !recebeuPagamentoApplePay, !recebeuAlertaDoBanco, !dispensouGuiaDoApplePay {
            Button { abrirGuiaDoApplePay = true } label: {
                HStack(spacing: 14) {
                    Image("Ilustracao3D-carteira")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 52, height: 52)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Regista sem escrever")
                            .font(Tema.fonte(16, .semibold))
                            .foregroundStyle(Tema.tinta)
                        Text("Configura uma vez e os pagamentos com Apple Pay entram sozinhos.")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 28)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(EscalaAoTocar())
            .overlay(alignment: .topTrailing) {
                Button {
                    withAnimation(Tema.Movimento.ou(Tema.Movimento.suave, reduzir: reduzirMovimento)) {
                        dispensouGuiaDoApplePay = true
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Tema.tintaSuave)
                        .frame(width: 28, height: 28)
                        .background(Tema.superficie.opacity(0.6), in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(EscalaAoTocar())
                .accessibilityLabel("Agora não")
            }
            .cartaoCafe()
            .sheet(isPresented: $abrirGuiaDoApplePay) { GuiaDoApplePayFolha() }
            .transition(.cartao)
        }
    }

    private func passo(_ numero: Int, _ titulo: String, _ texto: String, feito: Bool, acao: @escaping () -> Void) -> some View {
        Button(action: acao) {
            HStack(spacing: 14) {
                ZStack {
                    if feito {
                        Circle().fill(Tema.areia)
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Tema.ouro)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Circle().strokeBorder(Tema.separador, lineWidth: 1.5)
                        Text("\(numero)")
                            .font(Tema.fonte(13, .semibold))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                }
                .frame(width: 30, height: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo)
                        .font(Tema.fonte(15, .semibold))
                        .foregroundStyle(feito ? Tema.tintaSuave : Tema.tinta)
                    Text(texto)
                        .font(Tema.fonte(12))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tema.tintaSuave)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(EscalaAoTocar())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Passo \(numero) de 3: \(titulo)")
        .accessibilityValue(feito ? String(localized: "Feito") : String(localized: "Por fazer"))
        .accessibilityHint(texto)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Limites

    private struct LinhaDeLimite: Identifiable {
        let categoria: Categoria
        let gasto: Decimal
        let orcamento: Decimal
        let fracao: Double
        var id: PersistentIdentifier { categoria.persistentModelID }
    }

    private var linhasDeLimite: [LinhaDeLimite] {
        let linhas = categorias.compactMap { categoria -> LinhaDeLimite? in
            guard let orcamento = categoria.limite(em: .now), orcamento > .zero else { return nil }
            let gasto = gastoDoMes(em: categoria)
            let fracao = (gasto as NSDecimalNumber).doubleValue / (orcamento as NSDecimalNumber).doubleValue
            return LinhaDeLimite(categoria: categoria, gasto: gasto, orcamento: orcamento, fracao: fracao)
        }
        return Array(linhas.sorted { $0.fracao > $1.fracao }.prefix(2))
    }

    @ViewBuilder
    private var limites: some View {
        let linhas = linhasDeLimite
        if !linhas.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                TituloDeSeccao(titulo: "Os teus limites", acao: "Ver todos") { aoPlanear() }

                // Cada limite num cartão: ícone da categoria, nome, valores,
                // percentagem e barra — âmbar a partir de 75%, vermelha a 100%.
                VStack(spacing: 10) {
                    ForEach(linhas) { linha in
                        HStack(spacing: 12) {
                            IconeDeCategoria(categoria: linha.categoria, lado: 38)
                            VStack(alignment: .leading, spacing: 6) {
                                // Numa linha quando cabe; com letra grande, os
                                // valores descem para baixo do nome.
                                ViewThatFits(in: .horizontal) {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        nomeDoLimite(linha)
                                        Spacer(minLength: 4)
                                        valoresDoLimite(linha)
                                        CapsulaDePercentagem(fracao: linha.fracao)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(alignment: .firstTextBaseline) {
                                            nomeDoLimite(linha)
                                            Spacer(minLength: 4)
                                            CapsulaDePercentagem(fracao: linha.fracao)
                                        }
                                        valoresDoLimite(linha)
                                    }
                                }
                                BarraDeProgresso(fracao: linha.fracao, comEstado: true)
                            }
                        }
                        .padding(14)
                        .cartao(raio: 20)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(fraseDoLimite(linha))
                    }
                }
            }
        }
    }

    private func nomeDoLimite(_ linha: LinhaDeLimite) -> some View {
        Text(linha.categoria.nome.traduzido)
            .font(Tema.fonte(14, .semibold))
            .foregroundStyle(Tema.tinta)
            .lineLimit(1)
    }

    /// "148,58 € de 160 €" — o mesmo formato do Planear.
    private func valoresDoLimite(_ linha: LinhaDeLimite) -> some View {
        Text("\(FormatadorDeMoeda.texto(linha.gasto)) de \(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoInteiroAgrupado(linha.orcamento)))")
            .font(Tema.fonte(12))
            .monospacedDigit()
            .foregroundStyle(Tema.tintaSuave)
            .lineLimit(1)
            .fixedSize()
    }

    private func fraseDoLimite(_ linha: LinhaDeLimite) -> String {
        let percentagem = Int((linha.fracao * 100).rounded())
        let estado = linha.fracao >= 1 ? String(localized: "Limite ultrapassado.")
            : linha.fracao >= 0.75 ? String(localized: "Perto do limite.")
            : ""
        return String(localized: "\(linha.categoria.nome.traduzido): \(FormatadorDeMoeda.falado(linha.gasto)) de \(FormatadorDeMoeda.falado(linha.orcamento)), \(percentagem) por cento. \(estado)")
    }

    private func gastoDoMes(em categoria: Categoria) -> Decimal {
        let calendario = Calendar.current
        return transacoes
            .filter { transacao in
                transacao.tipo == .despesa
                    && transacao.categoria?.persistentModelID == categoria.persistentModelID
                    && calendario.isDate(transacao.data, equalTo: .now, toGranularity: .month)
            }
            .reduce(Decimal.zero) { $0 + $1.valor }
    }

    // MARK: - Últimos movimentos

    @ViewBuilder
    private var ultimosMovimentos: some View {
        let visiveis = Array(transacoes.prefix(2))
        // Sem movimentos, o passo 3 dos primeiros passos já convida a
        // registar — não se repete o convite aqui.
        if !visiveis.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                TituloDeSeccao(titulo: "Últimos movimentos", acao: "Ver todos") { aoVerTudo() }
                // Sem divisórias, como no frame — as linhas respiram sozinhas.
                VStack(spacing: 0) {
                    ForEach(visiveis) { transacao in
                        // Botão (e não só um gesto): afunda ao toque e o
                        // VoiceOver anuncia-o como tocável.
                        Button { transacaoEmEdicao = transacao } label: {
                            LinhaDeTransacao(transacao: transacao)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(EscalaAoTocar())
                        .accessibilityHint("Abre para editar")
                        .transition(.deslizarDeCima)
                    }
                }
            }
        }
    }
}

#Preview("Com dados") {
    HojeView()
        .environment(EstadoDoDescobrir())
        .modelContainer(ContentorDeDados.emMemoria())
}

#Preview("Vazio") {
    HojeView()
        .environment(EstadoDoDescobrir())
        .modelContainer(ContentorDeDados.emMemoria(comDadosDeExemplo: false))
}

private struct LinhaParaTi: View {
    let aviso: AvisoParaTi

    private var simbolo: String {
        switch aviso.tipo {
        case .prazo: "calendar"
        case .recuperar: "arrow.uturn.backward.circle"
        case .novidade: "sparkles"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: simbolo)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Tema.castanho)
                .frame(width: 36, height: 36)
                .background(Tema.bege, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(aviso.titulo)
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tinta)
                Text(aviso.detalhe)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if let valor = aviso.valor {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(String(localized: "paraTi.ate", defaultValue: "até", comment: "Antes do valor máximo a recuperar: \"até 900 €\""))
                        .font(Tema.fonte(11))
                        .foregroundStyle(Tema.tintaSuave)
                    Text(FormatadorDeMoeda.comSimbolo(FormatadorDeMoeda.textoInteiroAgrupado(valor), codigo: "EUR"))  // o Descobrir fala sempre em euros
                        .font(Tema.fonte(15, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Tema.tinta)
                }
                .fixedSize()
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Tema.tintaFosca)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

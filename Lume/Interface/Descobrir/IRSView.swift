import SwiftData
import SwiftUI

/// O IRS do ano: as deduções que já levas (a partir dos movimentos das
/// categorias ligadas ao IRS), os prazos e os guias.
struct IRSView: View {
    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss
    @Environment(EstadoDoDescobrir.self) private var estado
    @Query(sort: \Categoria.ordem) private var categorias: [Categoria]
    @Query private var transacoes: [Transacao]

    private var ano: Int { Calendar.current.component(.year, from: .now) }

    private var linhas: [LinhaDeDeducao] {
        let despesas = transacoes.compactMap { transacao -> DespesaParaIRS? in
            guard transacao.tipo == .despesa, let tipo = transacao.categoria?.deducao else { return nil }
            return DespesaParaIRS(tipo: tipo, valor: abs(transacao.valor), data: transacao.data)
        }
        return DeducoesDoIRS.calcular(despesas, ano: ano, parametros: estado.pacote?.parametros ?? [:], calendario: .current)
    }

    /// Categorias por ligar que têm uma sugestão óbvia pelo nome.
    private var sugestoes: [(Categoria, TipoDeDeducao)] {
        categorias.compactMap { categoria in
            guard categoria.deducao == nil, let tipo = DeducoesDoIRS.sugestao(paraCategoria: categoria.nome) else { return nil }
            return (categoria, tipo)
        }
    }

    private var prazos: [PrazoMarcado] { estado.prazos.filter { $0.prazo.tema == .irs } }
    private var guias: [Guia] {
        guard let pacote = estado.pacote else { return [] }
        return pacote.visiveis(pacote.guias).filter { $0.tema == .irs }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: "IRS", aoVoltar: { dismiss() })
                esteAno
                ligarCategorias
                prazosDoIRS
                escolhasQuePoupam
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .navigationTitle("IRS")
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Guia.self) { GuiaView(guia: $0) }
        .onAppear(perform: prepararParaCapturas)
    }

    // MARK: - Este ano

    private var esteAno: some View {
        VStack(alignment: .leading, spacing: 14) {
            Legenda("Este ano · \(String(ano))")
            if linhas.isEmpty {
                Text("Liga categorias ao IRS para ver aqui quanto já deduzes.")
                    .font(Tema.fonte(14))
                    .foregroundStyle(Tema.tintaSuave)
            } else {
                let total = linhas.reduce(Decimal.zero) { $0 + $1.deducao }
                Text("até \(FormatadorDeMoeda.texto(total)) de deduções")
                    .font(Tema.fonte(22, .semibold))
                    .foregroundStyle(Tema.tinta)
                ForEach(linhas) { linha in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(linha.tipo.titulo, systemImage: linha.tipo.simbolo)
                                .font(Tema.fonte(14, .medium))
                                .foregroundStyle(Tema.tinta)
                            Spacer()
                            Text(FormatadorDeMoeda.texto(linha.deducao))
                                .font(Tema.fonte(14, .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Tema.tinta)
                        }
                        if let teto = linha.teto, teto > 0 {
                            BarraDeProgresso(fracao: (linha.deducao / teto as NSDecimalNumber).doubleValue)
                            Text((linha.faltaParaOTeto ?? 0) > 0
                                 ? "Faltam \(FormatadorDeMoeda.texto(linha.faltaParaOTeto ?? 0)) em despesas para o teto de \(FormatadorDeMoeda.texto(teto))"
                                 : "Teto de \(FormatadorDeMoeda.texto(teto)) atingido")
                                .font(Tema.fonte(12))
                                .foregroundStyle(Tema.tintaSuave)
                        }
                    }
                }
                Text("Estimativa a partir dos teus movimentos. O valor certo está no e-fatura e no Portal das Finanças.")
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartaoCafe()
    }

    // MARK: - Ligar categorias

    @ViewBuilder
    private var ligarCategorias: some View {
        if !sugestoes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Ligar categorias ao IRS")
                    .font(Tema.fonte(16, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text("Assim a Lume conta estas despesas nas deduções. Podes mudar em Perfil → Categorias.")
                    .font(Tema.fonte(13))
                    .foregroundStyle(Tema.tintaSuave)
                ForEach(sugestoes, id: \.0.id) { categoria, tipo in
                    HStack {
                        Text("\(categoria.nome) → \(tipo.titulo)")
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tinta)
                        Spacer()
                        Button("Ligar") {
                            categoria.deducao = tipo
                            try? contexto.save()
                        }
                        .font(Tema.fonte(13, .semibold))
                        .foregroundStyle(Tema.castanho)
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao()
        }
    }

    // MARK: - Prazos e guias

    @ViewBuilder
    private var prazosDoIRS: some View {
        if !prazos.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                TituloDeSeccao(titulo: "Prazos")
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(prazos) { marcado in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(marcado.prazo.titulo)
                                    .font(Tema.fonte(15, .medium))
                                    .foregroundStyle(Tema.tinta)
                                Text(marcado.prazo.detalhe)
                                    .font(Tema.fonte(12))
                                    .foregroundStyle(Tema.tintaSuave)
                            }
                            Spacer()
                            Text(marcado.data.formatted(.dateTime.day().month(.abbreviated).locale(FormatadorDeMoeda.localidade)))
                                .font(Tema.fonte(13, .semibold))
                                .foregroundStyle(marcado.diasAte <= 7 ? Tema.aviso : Tema.castanho)
                        }
                    }
                    RodapeDeFontes(fontes: prazos.flatMap(\.prazo.fontes).unicos(por: \.url), revistoEm: estado.pacote?.revistoEm ?? "")
                }
                .padding(18)
                .cartao()
            }
        }
    }

    @ViewBuilder
    private var escolhasQuePoupam: some View {
        if !guias.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                TituloDeSeccao(titulo: "Escolhas que poupam")
                VStack(spacing: 0) {
                    ForEach(Array(guias.enumerated()), id: \.element.id) { indice, guia in
                        if indice > 0 {
                            Rectangle().fill(Tema.separador).frame(height: 1).padding(.leading, 16)
                        }
                        NavigationLink(value: guia) { LinhaDeGuia(guia: guia) }
                            .buttonStyle(EscalaAoTocar())
                    }
                }
                .padding(.vertical, 4)
                .cartao()
            }
        }
    }

    /// "-ligarIRS" liga as categorias sugeridas — só para capturas.
    private func prepararParaCapturas() {
        #if DEBUG
        guard CommandLine.arguments.contains("-ligarIRS") else { return }
        for (categoria, tipo) in sugestoes { categoria.deducao = tipo }
        try? contexto.save()
        #endif
    }
}

extension Array {
    /// Sem repetidos, pela ordem em que aparecem.
    func unicos<Chave: Hashable>(por chave: KeyPath<Element, Chave>) -> [Element] {
        var vistas = Set<Chave>()
        return filter { vistas.insert($0[keyPath: chave]).inserted }
    }
}

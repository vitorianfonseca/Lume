import SwiftData
import SwiftUI

/// Criar ou editar uma dívida. Numa compra a prestações, mostra logo
/// quanto custa a mais do que pagar de uma vez.
struct NovaDividaView: View {
    let divida: Divida?

    @Environment(\.modelContext) private var contexto
    @Environment(\.dismiss) private var dismiss

    @State private var nome: String
    @State private var tipo: TipoDeDivida
    @State private var saldo: Decimal?
    @State private var taxaPercentual: Decimal?
    @State private var prestacao: Decimal?
    @State private var diaDoMes: Int
    @State private var precoOriginal: Decimal?
    @State private var prestacoes: Int
    @State private var confirmarEliminar = false
    @State private var guardou = 0
    @FocusState private var focado: Bool

    init(divida: Divida?) {
        self.divida = divida
        _nome = State(initialValue: divida?.nome ?? "")
        _tipo = State(initialValue: divida?.tipo ?? .credito)
        _saldo = State(initialValue: divida?.saldo)
        _taxaPercentual = State(initialValue: divida.map { $0.taxaAnual * 100 })
        _prestacao = State(initialValue: divida?.prestacao)
        _diaDoMes = State(initialValue: divida?.diaDoMes ?? 1)
        _precoOriginal = State(initialValue: divida?.precoOriginal)
        _prestacoes = State(initialValue: divida?.prestacoesEmFalta ?? 3)
    }

    private var podeGuardar: Bool { oQueFalta == nil }

    /// O que falta para se poder guardar, pela ordem dos campos.
    private var oQueFalta: String? {
        if nome.trimmingCharacters(in: .whitespaces).isEmpty { return String(localized: "Falta o nome da dívida.") }
        if (saldo ?? 0) <= 0 { return String(localized: "Falta o valor em dívida.") }
        if (prestacao ?? 0) <= 0 { return String(localized: "Falta a prestação mensal.") }
        return nil
    }

    // O mesmo desenho da `FolhaDeFormulario`, com espaço para o "Eliminar"
    // por baixo do botão principal (que diz o que faz: adicionar ou guardar).
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(
                    legenda: "Dívidas",
                    titulo: divida == nil ? "Nova dívida" : "Editar dívida",
                    aoVoltar: { dismiss() },
                    simboloDeVoltar: "xmark"
                )
                campos
                VStack(spacing: 8) {
                    BotaoLume(
                        titulo: divida == nil ? "Adicionar dívida" : "Guardar alterações",
                        simbolo: divida == nil ? "plus" : "checkmark",
                        acao: guardar
                    )
                    .disabled(!podeGuardar)
                    if let oQueFalta {
                        Text(oQueFalta)
                            .font(Tema.fonte(12))
                            .foregroundStyle(Tema.tintaSuave)
                            .frame(maxWidth: .infinity)
                            .transition(.opacity)
                    }
                }
                .animation(Tema.Movimento.rapido, value: oQueFalta)
                if divida != nil {
                    BotaoLume(titulo: "Eliminar dívida", simbolo: "trash", estilo: .destrutivo) {
                        confirmarEliminar = true
                    }
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, Tema.topoDaFolha)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .scrollDismissesKeyboard(.interactively)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: guardou)
        .toolbar {
            // O teclado numérico não tem "Enter": um OK para o fechar.
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("OK") { focado = false }
                    .font(Tema.fonte(15, .semibold))
            }
        }
        .confirmationDialog("Eliminar esta dívida?", isPresented: $confirmarEliminar, titleVisibility: .visible) {
            Button("Eliminar", role: .destructive) { eliminar() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Sai do plano e dos totais das Dívidas. Não é possível desfazer.")
        }
    }

    @ViewBuilder
    private var campos: some View {
        CampoDeFormulario(legenda: "NOME") {
            campoDeTexto(String(localized: "Ex.: Cartão do banco"), texto: $nome)
                .submitLabel(.done)
        }
        CampoDeFormulario(legenda: "TIPO") {
            SeletorDeFormulario(titulo: "Tipo", selecao: $tipo.animation(Tema.Movimento.mola), texto: tipo.titulo) {
                ForEach(TipoDeDivida.allCases) { Text($0.titulo).tag($0) }
            }
        }
        if tipo == .fracionado {
            CampoDeFormulario(legenda: "PREÇO ORIGINAL") {
                campoDeEuros($precoOriginal)
                    .focused($focado)
            }
            CampoDeFormulario(legenda: "PRESTAÇÕES EM FALTA") {
                Stepper("\(prestacoes) prestações", value: $prestacoes, in: 1...120)
            }
        }
        CampoDeFormulario(legenda: tipo == .fracionado ? "AINDA EM DÍVIDA" : "SALDO EM DÍVIDA") {
            campoDeEuros($saldo)
                .focused($focado)
        }
        CampoDeFormulario(legenda: "PRESTAÇÃO MENSAL") {
            campoDeEuros($prestacao)
                .focused($focado)
        }
        CampoDeFormulario(legenda: "TAXA ANUAL (TAN %)") {
            TextField(value: $taxaPercentual, format: .number.precision(.fractionLength(0...3)).locale(FormatadorDeMoeda.localidade),
                      prompt: Text("0").foregroundStyle(Tema.placeholder)) { Text("Taxa") }
                .keyboardType(.decimalPad)
                .monospacedDigit()
                .focused($focado)
        }
        CampoDeFormulario(legenda: "DIA DO MÊS") {
            Stepper("Dia \(diaDoMes)", value: $diaDoMes, in: 1...31)
        }
        if tipo == .fracionado, let preco = precoOriginal, preco > 0, let prestacao, prestacao > 0 {
            let custo = PlanoDeDividas.custoReal(preco: preco, prestacao: prestacao, numero: prestacoes)
            VStack(alignment: .leading, spacing: 4) {
                Text("Vais pagar \(FormatadorDeMoeda.texto(custo.total))")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Text(custo.extra > 0
                     ? String(localized: "\(FormatadorDeMoeda.texto(custo.extra)) a mais do que pagar de uma vez.")
                     : String(localized: "Sem custo a mais do que pagar de uma vez."))
                    .font(Tema.fonte(13))
                    .foregroundStyle(custo.extra > 0 ? Tema.aviso : Tema.tintaSuave)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tema.bege, in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
            .transition(.cartao)
        }
    }

    private func eliminar() {
        guard let divida else { return }
        SomDoSistema.aviso.tocar()
        contexto.delete(divida)
        try? contexto.save()
        dismiss()
    }

    private func guardar() {
        let alvo = divida ?? Divida(nome: nome, tipo: tipo, saldo: 0, taxaAnual: 0, prestacao: 0, diaDoMes: diaDoMes)
        alvo.nome = nome.trimmingCharacters(in: .whitespaces)
        alvo.tipo = tipo
        alvo.saldo = saldo ?? 0
        alvo.taxaAnual = (taxaPercentual ?? 0) / 100
        alvo.prestacao = prestacao ?? 0
        alvo.diaDoMes = diaDoMes
        alvo.precoOriginal = tipo == .fracionado ? precoOriginal : nil
        alvo.prestacoesEmFalta = tipo == .fracionado ? prestacoes : nil
        if divida == nil { contexto.insert(alvo) }
        try? contexto.save()
        guardou += 1
        dismiss()
    }
}

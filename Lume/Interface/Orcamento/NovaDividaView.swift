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

    private var podeGuardar: Bool {
        !nome.trimmingCharacters(in: .whitespaces).isEmpty && (saldo ?? 0) > 0 && (prestacao ?? 0) > 0
    }

    var body: some View {
        FolhaDeFormulario(
            legenda: "Dívidas",
            titulo: divida == nil ? "Nova dívida" : "Editar dívida",
            textoDoBotao: "Guardar dívida",
            podeGuardar: podeGuardar,
            aoGuardar: guardar
        ) {
            CampoDeFormulario(legenda: "NOME") {
                campoDeTexto(String(localized: "Ex.: Cartão do banco"), texto: $nome)
            }
            CampoDeFormulario(legenda: "TIPO") {
                Picker("Tipo", selection: $tipo) {
                    ForEach(TipoDeDivida.allCases) { Text($0.titulo).tag($0) }
                }
                .labelsHidden()
                .tint(Tema.tinta)
            }
            if tipo == .fracionado {
                CampoDeFormulario(legenda: "PREÇO ORIGINAL") {
                    campoDeEuros($precoOriginal)
                }
                CampoDeFormulario(legenda: "PRESTAÇÕES EM FALTA") {
                    Stepper("\(prestacoes) prestações", value: $prestacoes, in: 1...120)
                }
            }
            CampoDeFormulario(legenda: tipo == .fracionado ? "AINDA EM DÍVIDA" : "SALDO EM DÍVIDA") {
                campoDeEuros($saldo)
            }
            CampoDeFormulario(legenda: "PRESTAÇÃO MENSAL") {
                campoDeEuros($prestacao)
            }
            CampoDeFormulario(legenda: "TAXA ANUAL (TAN %)") {
                TextField(value: $taxaPercentual, format: .number.precision(.fractionLength(0...3)).locale(FormatadorDeMoeda.localidade),
                          prompt: Text("0").foregroundStyle(Tema.placeholder)) { Text("Taxa") }
                    .keyboardType(.decimalPad)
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
                        .foregroundStyle(custo.extra > 0 ? Tema.aviso : Tema.positivo)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tema.bege, in: RoundedRectangle(cornerRadius: Tema.Raio.campo, style: .continuous))
            }
        }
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
        dismiss()
    }
}

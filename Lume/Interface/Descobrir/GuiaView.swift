import SwiftUI

/// Um guia do pacote: o resumo, as secções, uma lista para ir marcando e
/// as fontes.
struct GuiaView: View {
    let guia: Guia

    @Environment(\.dismiss) private var dismiss
    /// Os índices já marcados na lista, em JSON — fica só neste iPhone.
    @AppStorage private var marcadosJSON: String

    init(guia: Guia) {
        self.guia = guia
        _marcadosJSON = AppStorage(wrappedValue: "[]", "guia-\(guia.id)")
    }

    private var marcados: Set<Int> {
        Set((try? JSONDecoder().decode([Int].self, from: Data(marcadosJSON.utf8))) ?? [])
    }

    private func alternar(_ indice: Int) {
        var novos = marcados
        if novos.contains(indice) { novos.remove(indice) } else { novos.insert(indice) }
        marcadosJSON = (try? String(data: JSONEncoder().encode(novos.sorted()), encoding: .utf8)) ?? "[]"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: guia.tema.titulo, titulo: guia.titulo, aoVoltar: { dismiss() })

                Text(guia.resumo)
                    .font(Tema.fonte(15))
                    .foregroundStyle(Tema.tinta)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(guia.seccoes, id: \.self) { seccao in
                    VStack(alignment: .leading, spacing: 10) {
                        Legenda(seccao.titulo)
                        Text(seccao.texto)
                            .font(Tema.fonte(14))
                            .foregroundStyle(Tema.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cartao()
                }

                if !guia.checklist.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Legenda("Lista")
                        ForEach(Array(guia.checklist.enumerated()), id: \.offset) { indice, item in
                            let feito = marcados.contains(indice)
                            Button { alternar(indice) } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Image(systemName: feito ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(feito ? Tema.ouro : AnyShapeStyle(Tema.tintaFosca))
                                    Text(item)
                                        .font(Tema.fonte(14))
                                        .foregroundStyle(feito ? Tema.tintaSuave : Tema.tinta)
                                        .strikethrough(feito)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .sensoryFeedback(.selection, trigger: feito)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cartao()
                }

                RodapeDeFontes(fontes: guia.fontes, revistoEm: guia.revistoEm, aRever: guia.aRever(hoje: .now))
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .background(Tema.fundo)
        .navigationTitle(guia.titulo)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Uma linha que abre um guia.
struct LinhaDeGuia: View {
    let guia: Guia

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(guia.titulo)
                    .font(Tema.fonte(15, .medium))
                    .foregroundStyle(Tema.tinta)
                Text(guia.resumo)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineLimit(2)
            }
            .multilineTextAlignment(.leading)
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

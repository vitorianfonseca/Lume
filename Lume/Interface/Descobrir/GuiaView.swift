import SwiftUI

/// Um guia do pacote: o resumo, as secções, uma lista para ir marcando e
/// as fontes.
struct GuiaView: View {
    let guia: Guia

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
        EcraDoDescobrir(
            titulo: guia.titulo,
            legenda: guia.tema.titulo,
            tema: guia.tema,
            espacamento: 20,
            explicacao: guia.checklist.isEmpty ? nil : BotaoDeExplicacao(titulo: "A tua lista", pontos: [
                PontoDeExplicacao("checklist", "Vai marcando", "Toca num ponto da lista para o marcar como feito. Toca outra vez para desmarcar."),
                PontoDeExplicacao("iphone", "Só neste iPhone", "O que marcas fica guardado neste iPhone."),
            ])
        ) {
            Text(guia.resumo)
                .font(Tema.fonte(16))
                .foregroundStyle(Tema.tinta)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
                .entrada(0)

            ForEach(Array(guia.seccoes.enumerated()), id: \.offset) { indice, seccao in
                CartaoDeSeccao(titulo: seccao.titulo) {
                    Text(seccao.texto)
                        .font(Tema.fonte(14))
                        .foregroundStyle(Tema.tinta)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .entrada(indice + 1)
            }

            if !guia.checklist.isEmpty {
                lista.entrada(guia.seccoes.count + 1)
            }

            RodapeDeFontes(fontes: guia.fontes, revistoEm: guia.revistoEm, aRever: guia.aRever(hoje: .now))
        }
    }

    /// A lista para ir marcando, com quantos já estão feitos.
    private var lista: some View {
        let feitos = marcados.filter { guia.checklist.indices.contains($0) }.count
        let tudoFeito = feitos == guia.checklist.count
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Label("A tua lista", systemImage: "checklist")
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                Spacer()
                Text("\(feitos) de \(guia.checklist.count)")
                    .font(Tema.fonte(12, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Tema.castanho)
                    .numeroAnimado(Double(feitos))
            }
            BarraDeProgresso(fracao: Double(feitos) / Double(guia.checklist.count), altura: 5)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(guia.checklist.enumerated()), id: \.offset) { indice, item in
                    let feito = marcados.contains(indice)
                    Button {
                        withAnimation(Tema.Movimento.rapido) { alternar(indice) }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(feito ? Tema.castanho : Tema.tintaSuave.opacity(0.45), lineWidth: 1.5)
                                if feito {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Tema.castanho)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(Tema.superficie)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            .frame(width: 22, height: 22)
                            Text(item)
                                .font(Tema.fonte(14))
                                .foregroundStyle(feito ? Tema.tintaSuave : Tema.tinta)
                                .strikethrough(feito, color: Tema.tintaSuave)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                            Spacer(minLength: 0)
                        }
                        // ≥ 44 pt de altura por linha, para tocar sem falhar.
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.selection, trigger: feito)
                    .accessibilityAddTraits(feito ? [.isSelected] : [])
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cartao()
        // Lista completa: um toque de sucesso, só quando se fecha o último.
        .sensoryFeedback(trigger: tudoFeito) { _, agora in agora ? .success : nil }
    }
}

/// Uma linha que abre um guia.
struct LinhaDeGuia: View {
    let guia: Guia

    var body: some View {
        HStack(spacing: 12) {
            IconeDourado(simbolo: "book.closed.fill", lado: 38)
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

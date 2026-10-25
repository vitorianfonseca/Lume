import SwiftUI

/// "Fonte: …" e "Revisto em …" no fim de cada regra — sempre à vista. Uma
/// regra fora do prazo de validade leva a etiqueta "A rever".
struct RodapeDeFontes: View {
    let fontes: [Fonte]
    let revistoEm: String
    var aRever = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if aRever {
                Text("A rever")
                    .font(Tema.fonte(11, .semibold))
                    .foregroundStyle(Tema.aviso)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Tema.fundoDoAviso, in: Capsule())
            }
            ForEach(fontes, id: \.url) { fonte in
                Link(destination: fonte.url) {
                    HStack(spacing: 4) {
                        Text("Fonte: \(fonte.titulo)")
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(Tema.fonte(12, .medium))
                    .foregroundStyle(Tema.castanho)
                }
            }
            Text("Revisto em \(Self.dataLegivel(revistoEm))")
                .font(Tema.fonte(12))
                .foregroundStyle(Tema.tintaSuave)
        }
    }

    /// "2026-10-01" → "1 out. 2026"; um texto que não é data fica como está.
    static func dataLegivel(_ texto: String, calendario: Calendar = .current) -> String {
        guard let data = DataDoPacote.ler(texto, calendario: calendario) else { return texto }
        return data.formatted(.dateTime.day().month(.abbreviated).year().locale(FormatadorDeMoeda.localidade))
    }
}

/// "até 1 200 €/ano · estimativa" — nunca um valor certo.
struct EtiquetaDeEstimativa: View {
    let estimativa: Estimativa

    init(_ estimativa: Estimativa) { self.estimativa = estimativa }

    static func texto(_ estimativa: Estimativa) -> String {
        let sufixo = switch estimativa.periodo {
        case "mes": "/mês"
        case "ano": "/ano"
        default: ""
        }
        return "até \(FormatadorDeMoeda.textoInteiroAgrupado(estimativa.maximo)) €\(sufixo) · estimativa"
    }

    var body: some View {
        Text(Self.texto(estimativa))
            .font(Tema.fonte(12, .semibold))
            .foregroundStyle(Tema.castanho)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Tema.bege, in: Capsule())
    }
}

/// Um dos dez temas na grelha do Descobrir.
struct CartaoDeTema: View {
    let tema: TemaDoDescobrir
    let subtitulo: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: tema.simbolo)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Tema.castanho)
                .frame(width: 38, height: 38)
                .background(Tema.bege, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 3) {
                Text(tema.titulo)
                    .font(Tema.fonte(15, .semibold))
                    .foregroundStyle(Tema.tinta)
                    .lineLimit(2)
                Text(subtitulo)
                    .font(Tema.fonte(12))
                    .foregroundStyle(Tema.tintaSuave)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 138, alignment: .leading)
        .cartao()
    }
}

/// A nota de rodapé de todos os ecrãs do Descobrir.
struct AvisoInformativo: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.system(size: 12, weight: .medium))
            Text("Isto é informação, não aconselhamento. Confirma sempre na fonte oficial.")
                .font(Tema.fonte(12))
        }
        .foregroundStyle(Tema.tintaSuave)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Ecrã provisório para os temas que ainda não têm o seu.
struct EmBreveView: View {
    let tema: TemaDoDescobrir
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: tema.titulo, aoVoltar: { dismiss() })
                EstadoVazio(ilustracao: .lupa, titulo: "Em breve", texto: "Este tema está a ser preparado.")
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
        }
        .background(Tema.fundo)
        .navigationTitle(tema.titulo)
        .toolbar(.hidden, for: .navigationBar)
    }
}

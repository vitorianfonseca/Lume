import SwiftData
import SwiftUI

/// Um tema de conteúdo (Poupar, Momentos, Contratos, Proteção): os guias,
/// os direitos e os prazos desse tema, vindos do pacote.
struct TemaView: View {
    let tema: TemaDoDescobrir

    @Environment(\.dismiss) private var dismiss
    @Environment(EstadoDoDescobrir.self) private var estado

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                CabecalhoDeEcra(legenda: "Descobrir", titulo: tema.titulo, aoVoltar: { dismiss() }) {
                    IconeDeTema(tema: tema, lado: 48)
                }
                ConteudoDoTema(tema: tema)
                if tema == .contratos {
                    Fidelizacoes()
                }
                AvisoInformativo()
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .background(Tema.fundo)
        .navigationTitle(tema.titulo)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Guias, direitos e prazos de um tema — partilhado pelos ecrãs de tema.
struct ConteudoDoTema: View {
    let tema: TemaDoDescobrir

    @Environment(EstadoDoDescobrir.self) private var estado

    private var guias: [Guia] {
        guard let pacote = estado.pacote else { return [] }
        return pacote.visiveis(pacote.guias).filter { $0.tema == tema }
    }

    /// Os direitos deste tema, do mais certo ao menos certo.
    private var direitos: [(ResultadoDeDireito, String?)] {
        let r = estado.resultado
        return r.temDireito.map { ($0, nil) }
            + r.quase.map { ($0, $0.passoEmFalta.map { String(localized: "Falta: \($0)") }) }
            + r.talvez.map { ($0, String(localized: "Faltam respostas para saber.")) }
            + r.futuro.map { ($0, $0.direito.futuroTexto) }
    }

    private var direitosDoTema: [(ResultadoDeDireito, String?)] { direitos.filter { $0.0.direito.tema == tema } }
    private var prazos: [PrazoMarcado] { estado.prazos.filter { $0.prazo.tema == tema } }

    var body: some View {
        if guias.isEmpty && direitosDoTema.isEmpty && prazos.isEmpty {
            EstadoVazio(ilustracao: .lupa, titulo: String(localized: "Em breve"), texto: String(localized: "Ainda não há conteúdo confirmado para este tema."))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        if !guias.isEmpty {
            seccao("Guias") {
                ForEach(Array(guias.enumerated()), id: \.element.id) { indice, guia in
                    if indice > 0 { Divisoria(recuo: 66) }
                    NavigationLink(value: guia) { LinhaDeGuia(guia: guia) }
                        .buttonStyle(ToqueDeCartao())
                }
            }
        }
        if !direitosDoTema.isEmpty {
            seccao("Apoios e direitos") {
                ForEach(Array(direitosDoTema.enumerated()), id: \.element.0.id) { indice, par in
                    if indice > 0 { Divisoria(recuo: 70) }
                    NavigationLink(value: par.0) { LinhaDeDireito(resultado: par.0, nota: par.1) }
                        .buttonStyle(ToqueDeCartao())
                }
            }
        }
        if !prazos.isEmpty {
            seccao("Prazos") {
                ForEach(Array(prazos.enumerated()), id: \.element.id) { indice, marcado in
                    if indice > 0 { Divisoria(recuo: 70) }
                    LinhaDePrazo(marcado: marcado, mostrarSeta: false)
                }
            }
        }
    }

    private func seccao<Conteudo: View>(_ titulo: String, @ViewBuilder conteudo: () -> Conteudo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: titulo)
            VStack(spacing: 0) { conteudo() }
                .padding(.vertical, 4)
                .cartao()
        }
    }
}

/// As fidelizações das contas fixas, por ordem de fim. O aviso 30 dias
/// antes já vem do `NotificadorDeRecorrentes`.
private struct Fidelizacoes: View {
    @Query(sort: \Recorrente.nome) private var recorrentes: [Recorrente]

    private var comFidelizacao: [Recorrente] {
        recorrentes.filter { $0.ativa && $0.fimDaFidelizacao != nil }
            .sorted { ($0.fimDaFidelizacao ?? .distantFuture) < ($1.fimDaFidelizacao ?? .distantFuture) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TituloDeSeccao(titulo: "Fidelizações")
            VStack(alignment: .leading, spacing: 14) {
                if comFidelizacao.isEmpty {
                    Text("Nenhuma conta fixa com fidelização. Junta a data de fim em Contas fixas e a Lume avisa-te 30 dias antes — boa altura para comparar e negociar.")
                        .font(Tema.fonte(13))
                        .foregroundStyle(Tema.tintaSuave)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(comFidelizacao) { recorrente in
                        HStack(spacing: 12) {
                            Image(systemName: "signature")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tema.castanho)
                                .frame(width: 18)
                            Text(recorrente.nome)
                                .font(Tema.fonte(15))
                                .foregroundStyle(Tema.tinta)
                            Spacer()
                            if let fim = recorrente.fimDaFidelizacao {
                                Text("até \(fim.formatted(.dateTime.day().month(.abbreviated).year().locale(FormatadorDeMoeda.localidade)))")
                                    .font(Tema.fonte(13, .medium))
                                    .foregroundStyle(fim < .now.addingTimeInterval(30 * 86_400) ? Tema.aviso : Tema.tintaSuave)
                            }
                        }
                    }
                }
                NavigationLink {
                    RecorrentesView()
                } label: {
                    HStack(spacing: 4) {
                        Text("Abrir contas fixas")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .font(Tema.fonte(14, .medium))
                    .foregroundStyle(Tema.castanho)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao()
        }
    }
}

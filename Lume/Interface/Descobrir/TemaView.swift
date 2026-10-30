import SwiftData
import SwiftUI

/// Um tema de conteúdo (Poupar, Momentos, Contratos, Proteção): os guias,
/// os direitos e os prazos desse tema, vindos do pacote.
struct TemaView: View {
    let tema: TemaDoDescobrir

    var body: some View {
        EcraDoDescobrir(titulo: tema.titulo, tema: tema, explicacao: tema == .contratos ? BotaoDeExplicacao(titulo: "Fidelizações", pontos: [
            PontoDeExplicacao("calendar", "A data de fim", "Junta a data de fim da fidelização em Contas fixas."),
            PontoDeExplicacao("bell", "Aviso 30 dias antes", "A Lume avisa-te 30 dias antes: boa altura para comparar e negociar."),
        ]) : nil) {
            ConteudoDoTema(tema: tema)
            if tema == .contratos {
                Fidelizacoes().entrada(3)
            }
        }
    }
}

/// Guias, direitos e prazos de um tema — partilhado pelos ecrãs de tema.
struct ConteudoDoTema: View {
    let tema: TemaDoDescobrir
    /// Onde começa a cascata de entrada (os simuladores de Casa e Trabalho
    /// vêm antes).
    var ordemInicial = 0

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
                .entrada(ordemInicial)
        }
        if !guias.isEmpty {
            SeccaoDoDescobrir(titulo: "Guias") {
                CartaoDeLinhas {
                    ForEach(Array(guias.enumerated()), id: \.element.id) { indice, guia in
                        if indice > 0 { Divisoria(recuo: 66) }
                        NavigationLink(value: guia) { LinhaDeGuia(guia: guia) }
                            .buttonStyle(ToqueDeCartao())
                    }
                }
            }
            .entrada(ordemInicial)
        }
        if !direitosDoTema.isEmpty {
            SeccaoDoDescobrir(titulo: "Apoios e direitos") {
                CartaoDeLinhas {
                    ForEach(Array(direitosDoTema.enumerated()), id: \.element.0.id) { indice, par in
                        if indice > 0 { Divisoria(recuo: 70) }
                        NavigationLink(value: par.0) { LinhaDeDireito(resultado: par.0, nota: par.1) }
                            .buttonStyle(ToqueDeCartao())
                    }
                }
            }
            .entrada(ordemInicial + 1)
        }
        if !prazos.isEmpty {
            SeccaoDoDescobrir(titulo: "Prazos") {
                CartaoDeLinhas {
                    ForEach(Array(prazos.enumerated()), id: \.element.id) { indice, marcado in
                        if indice > 0 { Divisoria(recuo: 70) }
                        LinhaDePrazo(marcado: marcado, mostrarSeta: false)
                    }
                }
            }
            .entrada(ordemInicial + 2)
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
        SeccaoDoDescobrir(titulo: "Fidelizações") {
            VStack(alignment: .leading, spacing: 14) {
                if comFidelizacao.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sem fidelizações")
                            .font(Tema.fonte(15, .semibold))
                            .foregroundStyle(Tema.tinta)
                        Text("Telemóvel, internet, ginásio…")
                            .font(Tema.fonte(13))
                            .foregroundStyle(Tema.tintaSuave)
                    }
                } else {
                    ForEach(comFidelizacao) { recorrente in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: "signature")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Tema.castanho)
                                .frame(width: 18)
                            Text(recorrente.nome)
                                .font(Tema.fonte(15))
                                .foregroundStyle(Tema.tinta)
                                .lineLimit(2)
                            Spacer(minLength: 8)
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
                    LigacaoComSeta(titulo: "Abrir contas fixas")
                }
                .buttonStyle(EscalaAoTocar())
                .padding(.bottom, -10)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cartao()
        }
    }
}

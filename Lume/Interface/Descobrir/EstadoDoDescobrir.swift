import Foundation
import Observation

/// O estado partilhado do Descobrir: o pacote de regras, os resultados do
/// motor e os avisos "Para ti". Vive na RaizView e chega a todos os ecrãs.
@MainActor
@Observable
final class EstadoDoDescobrir {
    /// `nil` quando o pacote não carregou — aí `erro` diz porquê.
    private(set) var pacote: PacoteDePais?
    private(set) var erro: String?
    private(set) var resultado = ResultadoDosDireitos()
    private(set) var prazos: [PrazoMarcado] = []
    private(set) var paraTi: [AvisoParaTi] = []
    /// As verificações do Recupera que se aplicam a esta pessoa.
    private(set) var verificacoes: [Verificacao] = []
    /// As respostas do último cálculo, para o progresso do questionário.
    private(set) var respostas = Respostas()

    /// Pedido de navegação vindo de fora (ex.: um aviso "Para ti" do Resumo).
    var temaPedido: TemaDoDescobrir?

    init(pacote: Result<PacoteDePais, Error> = CarregadorDePacote.portugalNaLinguaDaApp) {
        switch pacote {
        case .success(let carregado): self.pacote = carregado
        case .failure(let falha): erro = String(describing: falha)
        }
    }

    var progressoDoQuestionario: Double {
        guard let pacote else { return 0 }
        return Questionario.progresso(pacote, respostas)
    }

    /// A idade de hoje, a partir da data de nascimento do questionário.
    func idade(hoje: Date = .now, calendario: Calendar = .current) -> Int? {
        guard case .numero(let valor) = respostas.comDerivados(hoje: hoje, calendario: calendario)["idade"] else { return nil }
        return (valor as NSDecimalNumber).intValue
    }

    func recalcular(perfil: PerfilFinanceiro, estados: [EstadoDeVerificacao], hoje: Date, calendario: Calendar = .current) {
        guard let pacote else { return }
        respostas = perfil.respostas
        resultado = MotorDeDireitos.avaliar(pacote, respostas: respostas, hoje: hoje, calendario: calendario)
        prazos = CalendarioDePrazos.proximos(pacote, respostas: respostas, hoje: hoje, calendario: calendario)

        // "Por ver" é tudo o que ainda não foi marcado como feito ou como
        // não aplicável — incluindo o que nunca foi aberto.
        let fechadas = Set(estados.filter { $0.estado != .porVer }.map(\.idDaVerificacao))
        let completas = respostas.comDerivados(hoje: hoje, calendario: calendario)
        verificacoes = pacote.visiveis(pacote.verificacoes).filter { verificacao in
            (verificacao.mostrarSe?.avaliar(completas) ?? .sim) != .nao
        }
        let porVer = verificacoes.filter { !fechadas.contains($0.id) }
        // No "Para ti" só entra o que sabemos que é da pessoa: uma verificação
        // com condição por responder (desconhecida) fica de fora, como os prazos.
        let porVerParaTi = porVer.filter { ($0.mostrarSe?.avaliar(completas) ?? .sim) == .sim }
        let vistos = Set(perfil.direitosVistos)
        let novidades = resultado.temDireito.filter { !vistos.contains($0.id) }
        paraTi = ParaTi.escolher(prazos: prazos, verificacoesPorVer: porVerParaTi, novidades: novidades)
    }
}

import Foundation
import Testing
@testable import Lume

@Suite("Perfil: o estado do iCloud é verdadeiro, nunca escrito à mão")
struct EstadoDoICloudTests {
    private let agora = Date(timeIntervalSince1970: 1_800_000_000)
    private let lisboa = Locale(identifier: "pt_PT")

    @Test("Sem iCloud no contentor, diz que os dados ficam só neste iPhone")
    func armazenamentoLocal() {
        let estado = EstadoDoICloud.descrever(armazenamento: .local, conta: .disponivel, ultimaSincronizacao: nil, ultimoErro: false, agora: agora, localidade: lisboa)
        #expect(estado.texto == "Só neste iPhone · iCloud indisponível")
        #expect(estado.aviso)
    }

    @Test("Sem conta iCloud no iPhone")
    func semConta() {
        let estado = EstadoDoICloud.descrever(armazenamento: .iCloud, conta: .semConta, ultimaSincronizacao: nil, ultimoErro: false, agora: agora, localidade: lisboa)
        #expect(estado.texto == "Sem conta iCloud · os dados ficam neste iPhone")
        #expect(estado.aviso)
    }

    @Test("Ainda sem nenhuma sincronização terminada")
    func aSincronizar() {
        let estado = EstadoDoICloud.descrever(armazenamento: .iCloud, conta: .disponivel, ultimaSincronizacao: nil, ultimoErro: false, agora: agora, localidade: lisboa)
        #expect(estado.texto == "iCloud ativo · a sincronizar")
        #expect(!estado.aviso)
    }

    @Test("Com a última sincronização: há instantes, ou há quanto tempo")
    func ultimaSincronizacao() {
        let recente = EstadoDoICloud.descrever(armazenamento: .iCloud, conta: .disponivel, ultimaSincronizacao: agora.addingTimeInterval(-20), ultimoErro: false, agora: agora, localidade: lisboa)
        #expect(recente.texto == "iCloud atualizado · há instantes")
        let antiga = EstadoDoICloud.descrever(armazenamento: .iCloud, conta: .disponivel, ultimaSincronizacao: agora.addingTimeInterval(-3 * 3600), ultimoErro: false, agora: agora, localidade: lisboa)
        #expect(antiga.texto == "iCloud atualizado · há 3 horas")
    }

    @Test("Um erro na última sincronização é dito")
    func comErro() {
        let estado = EstadoDoICloud.descrever(armazenamento: .iCloud, conta: .disponivel, ultimaSincronizacao: agora, ultimoErro: true, agora: agora, localidade: lisboa)
        #expect(estado.texto == "iCloud com um erro · vai tentar de novo")
        #expect(estado.aviso)
    }

    @Test("A versão vem do bundle, com o número da compilação")
    func versaoDoBundle() {
        #expect(EstadoDoICloud.versao(["CFBundleShortVersionString": "1.2", "CFBundleVersion": "7"]) == "versão 1.2 (7)")
        #expect(EstadoDoICloud.versao([:]) == "versão desconhecida")
    }
}

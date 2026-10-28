import Foundation
import Testing
@testable import Lume

@Suite("Lumi: o caminho para cancelar uma subscrição")
struct CancelamentoDeSubscricaoTests {
    @Test("Serviços conhecidos têm a página de cancelamento, escrevam-se como se escreverem", arguments: ["netflix", "Netflix PT", "NETFLIX Premium"])
    func netflix(_ nome: String) {
        #expect(CancelamentoDeSubscricao.caminho(nome: nome).paginaDoServico?.host == "www.netflix.com")
    }

    @Test("O Spotify leva à página da conta")
    func spotify() {
        #expect(CancelamentoDeSubscricao.caminho(nome: "Spotify Duo").paginaDoServico?.host == "www.spotify.com")
    }

    @Test("Um serviço desconhecido não tem página, mas tem o pedido escrito com o nome")
    func desconhecido() {
        let caminho = CancelamentoDeSubscricao.caminho(nome: "Ginásio do Bairro")
        #expect(caminho.paginaDoServico == nil)
        #expect(caminho.textoDoPedido.contains("Ginásio do Bairro"))
    }
}

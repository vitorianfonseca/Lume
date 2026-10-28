import Testing
import Foundation
@testable import Lume

struct TemporizadorDeBloqueioTests {
    private func data(_ segundosDesdeAReferencia: Double) -> Date {
        Date(timeIntervalSinceReferenceDate: segundosDesdeAReferencia)
    }

    @Test("Com atraso imediato, qualquer tempo em segundo plano pede autenticação")
    func imediato() {
        let ultima = data(1000)
        #expect(TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1000.5), atraso: .imediato))
        #expect(TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1060), atraso: .imediato))
    }

    @Test("Com 1 minuto de tolerância, só bloqueia depois de 60 segundos")
    func umMinuto() {
        let ultima = data(1000)
        #expect(!TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1030), atraso: .umMinuto))
        #expect(!TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1059.9), atraso: .umMinuto))
        #expect(TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1060), atraso: .umMinuto))
        #expect(TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1200), atraso: .umMinuto))
    }

    @Test("Com 5 minutos de tolerância, uma troca rápida de app não pede Face ID outra vez")
    func cincoMinutos() {
        let ultima = data(1000)
        #expect(!TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1010), atraso: .cincoMinutos))
        #expect(TemporizadorDeBloqueio.deveBloquear(desde: ultima, agora: data(1300), atraso: .cincoMinutos))
    }

    @Test("Sem nenhuma vez anterior registada (instalação nova), bloqueia sempre")
    func semHistorico() {
        let nuncaAtivo = Date(timeIntervalSinceReferenceDate: 0)
        #expect(TemporizadorDeBloqueio.deveBloquear(desde: nuncaAtivo, agora: .now, atraso: .cincoMinutos))
    }

    @Test("Arranque a frio já 'a confirmar' e sem pedido feito: ao ficar ativa, pede o Face ID")
    func pedidoEmFaltaAoAtivar() {
        // O caso que deixava a app presa em "A confirmar…" para sempre.
        #expect(TemporizadorDeBloqueio.devePedirAoAtivar(bloqueioAtivo: true, autenticado: false, aEsperar: true, pedidoEmCurso: false))
        // Com um pedido já a decorrer, não pede outro (o painel do sistema também passa por `.active`).
        #expect(!TemporizadorDeBloqueio.devePedirAoAtivar(bloqueioAtivo: true, autenticado: false, aEsperar: true, pedidoEmCurso: true))
        // Já desbloqueada, com o teclado do código à vista ou sem bloqueio: nada a pedir.
        #expect(!TemporizadorDeBloqueio.devePedirAoAtivar(bloqueioAtivo: true, autenticado: true, aEsperar: false, pedidoEmCurso: false))
        #expect(!TemporizadorDeBloqueio.devePedirAoAtivar(bloqueioAtivo: true, autenticado: false, aEsperar: false, pedidoEmCurso: false))
        #expect(!TemporizadorDeBloqueio.devePedirAoAtivar(bloqueioAtivo: false, autenticado: false, aEsperar: true, pedidoEmCurso: false))
    }
}

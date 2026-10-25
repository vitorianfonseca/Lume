import Foundation
import Observation

/// O estado partilhado do Descobrir: o pacote de regras, os resultados do
/// motor e os avisos "Para ti". Vive na RaizView e chega a todos os ecrãs.
@MainActor
@Observable
final class EstadoDoDescobrir {
    /// Pedido de navegação vindo de fora (ex.: um aviso "Para ti" do Resumo).
    var temaPedido: TemaDoDescobrir?
}

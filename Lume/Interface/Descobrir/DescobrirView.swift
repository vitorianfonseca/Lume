import SwiftUI

/// O separador Descobrir: o mundo à volta do teu dinheiro.
struct DescobrirView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CabecalhoDeEcra(legenda: "O mundo à volta do teu dinheiro", titulo: "Descobrir")
            }
            .padding(.horizontal, Tema.margemDoEcra)
            .padding(.top, 4)
        }
        .background(Tema.fundo)
    }
}

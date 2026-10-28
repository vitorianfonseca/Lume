import Foundation

/// A Lume não cancela serviços — não tem acesso às contas da Netflix nem do
/// ginásio. O que faz é levar a pessoa ao sítio certo: a página de
/// cancelamento do serviço, quando é conhecida, ou o pedido já escrito para
/// enviar. As assinaturas pagas pela App Store abrem na folha da Apple.
nonisolated enum CancelamentoDeSubscricao {
    struct Caminho: Equatable, Sendable {
        var paginaDoServico: URL?
        var textoDoPedido: String
    }

    /// Por palavra que aparece no nome (minúsculas) → página de cancelamento.
    static let paginas: [(String, String)] = [
        ("netflix", "https://www.netflix.com/cancelplan"),
        ("spotify", "https://www.spotify.com/account/subscription/"),
        ("disney", "https://www.disneyplus.com/account/subscription"),
        ("youtube", "https://www.youtube.com/paid_memberships"),
        ("prime", "https://www.amazon.es/gp/primecentral"),
        ("amazon", "https://www.amazon.es/gp/primecentral"),
    ]

    static func caminho(nome: String, hoje: Date = .now) -> Caminho {
        let chave = nome.lowercased()
        let pagina = paginas.first { chave.contains($0.0) }.flatMap { URL(string: $0.1) }
        let data = hoje.formatted(date: .long, time: .omitted)
        let texto = String(localized: """
            Assunto: Cancelamento da subscrição \(nome)

            Olá,

            Venho por este meio pedir o cancelamento da minha subscrição \(nome), com efeito no fim do período já pago. Peço que me confirmem o cancelamento por escrito e que não seja feita nenhuma cobrança a partir dessa data.

            Obrigado/a,
            [O teu nome]
            \(data)
            """)
        return Caminho(paginaDoServico: pagina, textoDoPedido: texto)
    }
}

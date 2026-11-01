import Foundation
import PDFKit
import UIKit
import Vision

/// Transforma o que se digitalizou ou importou num documento guardável:
/// um PDF leve, uma miniatura e o texto lido (OCR, no iPhone, sem rede).
nonisolated enum ProcessadorDeDocumentos {
    struct Resultado: Sendable {
        var pdf: Data
        var miniatura: Data?
        var texto: String
        var paginas: Int
    }

    /// Páginas fotografadas (câmara de documentos ou Fotos) → um PDF.
    static func deImagens(_ imagens: [UIImage]) async -> Resultado? {
        guard !imagens.isEmpty else { return nil }
        return await Task.detached(priority: .userInitiated) {
            // Reduzidas e em JPEG: um documento de 3 páginas fica com
            // centenas de KB em vez de dezenas de MB, e sincroniza.
            let paginas = imagens.compactMap { reduzir($0, lado: 2000) }
            let largura: CGFloat = 595 // A4 em pontos
            let renderizador = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: largura, height: largura * 1.414))
            let pdf = renderizador.pdfData { contexto in
                for pagina in paginas {
                    let altura = largura * pagina.size.height / max(pagina.size.width, 1)
                    let caixa = CGRect(x: 0, y: 0, width: largura, height: altura)
                    contexto.beginPage(withBounds: caixa, pageInfo: [:])
                    pagina.draw(in: caixa)
                }
            }
            var textos: [String] = []
            for pagina in paginas {
                if let cg = pagina.cgImage { textos.append(lerTexto(cg)) }
            }
            return Resultado(
                pdf: pdf,
                miniatura: paginas.first.flatMap { reduzir($0, lado: 360)?.jpegData(compressionQuality: 0.7) },
                texto: textos.joined(separator: "\n"),
                paginas: paginas.count
            )
        }.value
    }

    /// Um PDF importado (Ficheiros). Se não tiver texto (um PDF que é só
    /// uma fotografia), lê as primeiras páginas por OCR.
    static func dePDF(_ dados: Data) async -> Resultado? {
        await Task.detached(priority: .userInitiated) {
            guard let documento = PDFDocument(data: dados), documento.pageCount > 0 else { return nil }
            var texto = documento.string ?? ""
            if texto.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 {
                texto = (0..<min(documento.pageCount, 5)).compactMap { i -> String? in
                    guard let pagina = documento.page(at: i) else { return nil }
                    let caixa = pagina.bounds(for: .mediaBox)
                    let escala = 2000 / max(caixa.width, caixa.height, 1)
                    let imagem = pagina.thumbnail(of: CGSize(width: caixa.width * escala, height: caixa.height * escala), for: .mediaBox)
                    return imagem.cgImage.map(lerTexto)
                }.joined(separator: "\n")
            }
            let miniatura = documento.page(at: 0)?.thumbnail(of: CGSize(width: 360, height: 480), for: .mediaBox)
            return Resultado(pdf: dados, miniatura: miniatura?.jpegData(compressionQuality: 0.7), texto: texto, paginas: documento.pageCount)
        }.value
    }

    /// OCR de uma página, em português e inglês.
    static func lerTexto(_ imagem: CGImage) -> String {
        let pedido = VNRecognizeTextRequest()
        pedido.recognitionLevel = .accurate
        pedido.usesLanguageCorrection = true
        pedido.recognitionLanguages = ["pt-PT", "en-US"]
        try? VNImageRequestHandler(cgImage: imagem).perform([pedido])
        return (pedido.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    private static func reduzir(_ imagem: UIImage, lado: CGFloat) -> UIImage? {
        let maior = max(imagem.size.width, imagem.size.height)
        let escala = min(1, lado / max(maior, 1))
        let tamanho = CGSize(width: imagem.size.width * escala, height: imagem.size.height * escala)
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        let reduzida = UIGraphicsImageRenderer(size: tamanho, format: formato).image { _ in
            imagem.draw(in: CGRect(origin: .zero, size: tamanho))
        }
        // Volta a abrir do JPEG para o PDF guardar o JPEG (e não pixels crus).
        return reduzida.jpegData(compressionQuality: 0.72).flatMap(UIImage.init(data:))
    }

    /// Um ficheiro temporário com o PDF, para partilhar ou abrir noutra app.
    static func ficheiroTemporario(_ pdf: Data, titulo: String) -> URL? {
        let nome = titulo.components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>")).joined(separator: "-")
        let url = FileManager.default.temporaryDirectory.appending(path: "\(nome.isEmpty ? "Documento" : nome).pdf")
        do {
            try pdf.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            return nil
        }
    }
}

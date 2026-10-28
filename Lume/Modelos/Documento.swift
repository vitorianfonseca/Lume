import Foundation
import SwiftData

/// Um documento financeiro digitalizado: o PDF, uma miniatura e o texto
/// lido, para a Lumi o encontrar quando se pede. Tudo opcional ou com
/// valor por omissão, como o CloudKit exige.
@Model
final class Documento {
    /// Estável entre dispositivos — usado na cópia de segurança.
    var id: UUID = UUID()
    var titulo: String = ""
    var tipoRaw: String = TipoDeDocumento.outro.rawValue
    /// Quem o emitiu: "EDP", "Fidelidade"…
    var entidade: String = ""
    /// A data do documento (não a de quando foi digitalizado).
    var data: Date?
    var valor: Decimal?
    /// O texto lido (OCR) — para procurar.
    var texto: String = ""
    var nota: String = ""
    var paginas: Int = 0
    @Attribute(.externalStorage) var pdf: Data?
    @Attribute(.externalStorage) var miniatura: Data?
    var criadoEm: Date = Date.now
    /// A pasta onde está (`PastaDeDocumentos.id`); `nil` é solto, na raiz.
    var pastaID: UUID?

    var tipo: TipoDeDocumento {
        get { TipoDeDocumento(rawValue: tipoRaw) ?? .outro }
        set { tipoRaw = newValue.rawValue }
    }

    var ficha: FichaDeDocumento {
        FichaDeDocumento(id: id, titulo: titulo, tipo: tipo, entidade: entidade, data: data, valor: valor, texto: texto)
    }

    init(titulo: String, tipo: TipoDeDocumento, entidade: String = "", data: Date? = nil, valor: Decimal? = nil,
         texto: String = "", paginas: Int = 0, pdf: Data? = nil, miniatura: Data? = nil) {
        self.id = UUID()
        self.titulo = titulo
        self.tipoRaw = tipo.rawValue
        self.entidade = entidade
        self.data = data
        self.valor = valor
        self.texto = texto
        self.paginas = paginas
        self.pdf = pdf
        self.miniatura = miniatura
        self.criadoEm = .now
    }
}

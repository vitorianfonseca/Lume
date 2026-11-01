// A capa do README: o papel de seda dourada, o ícone, o título e três ecrãs.
// uso: swift docs/ferramentas/capa.swift <pasta-com-screenshots> docs/icon.png docs/capa-claro.png
//      (com "escuro" no nome de saída, usa a paleta escura). Converter depois para .jpg.
import SwiftUI
import AppKit

struct Paleta {
    let fundo: [Color]; let brilho: Color; let ouro: [Color]; let grao: Color; let opFio: Double
}
func c(_ h: UInt32, _ a: Double = 1) -> Color {
    Color(red: Double((h >> 16) & 255) / 255, green: Double((h >> 8) & 255) / 255, blue: Double(h & 255) / 255).opacity(a)
}
let claro = Paleta(fundo: [c(0xF7F1E7), c(0xF1E6D3), c(0xE6D3B5)], brilho: c(0xFFDDA0),
                   ouro: [c(0x8F4F0F), c(0xC78F44), c(0xF9CC81), c(0xFFF1C2), c(0xE5AE5D), c(0xA45D14), c(0xF5C873)],
                   grao: c(0x5A3A1A), opFio: 0.75)
let escuro_ = Paleta(fundo: [c(0x1E1611), c(0x17110D), c(0x0E0A08)], brilho: c(0xC98A3A),
                    ouro: [c(0x7A420C), c(0xC78F44), c(0xF9CC81), c(0xFFF1C2), c(0xE5AE5D), c(0x8F4F0F), c(0xF5C873)],
                    grao: c(0xFFE9C4), opFio: 0.5)

struct Gerador { var s: UInt64; mutating func n() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 11) / Double(1 << 53) } }

func onda(_ x: Double, _ fase: Double, _ amp: Double) -> Double {
    sin(x * 2.1 + fase) * amp + sin(x * 4.7 + fase * 1.7) * amp * 0.35
}

struct Papel: View {
    let p: Paleta; let w: CGFloat; let h: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let W = size.width, H = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: p.fundo), startPoint: .zero, endPoint: CGPoint(x: W, y: H)))
            // luz quente
            var luz = ctx; luz.addFilter(.blur(radius: W * 0.12))
            luz.fill(Path(ellipseIn: CGRect(x: W * 0.45, y: H * 0.35, width: W * 0.7, height: H * 0.6)), with: .color(p.brilho.opacity(0.55)))
            luz.fill(Path(ellipseIn: CGRect(x: -W * 0.15, y: -H * 0.25, width: W * 0.5, height: H * 0.5)), with: .color(p.brilho.opacity(0.25)))

            // fitas de seda: feixes de fios finos que torcem (a largura passa por zero)
            struct Fita { let base: Double; let subida: Double; let fase: Double; let larg: Double; let n: Int; let op: Double; let torcao: Double }
            let fitas = [
                Fita(base: 1.02, subida: 0.62, fase: 0.4, larg: 0.16, n: 90, op: 1.0, torcao: 2.6),
                Fita(base: 1.10, subida: 0.55, fase: 2.2, larg: 0.09, n: 60, op: 0.7, torcao: 3.4),
                Fita(base: 0.92, subida: 0.75, fase: 4.1, larg: 0.05, n: 40, op: 0.5, torcao: 4.2),
            ]
            for f in fitas {
                for k in 0..<f.n {
                    let u = Double(k) / Double(f.n - 1) - 0.5
                    var path = Path()
                    let passos = 300
                    for j in 0...passos {
                        let x = Double(j) / Double(passos)
                        let centro = f.base - f.subida * pow(x, 1.25) + 0.07 * sin(x * 4.2 + f.fase)
                        let largura = f.larg * sin(x * f.torcao + f.fase) * (0.6 + 0.4 * x)
                        let y = centro + u * largura
                        let pt = CGPoint(x: (x * 1.15 - 0.05) * W, y: y * H)
                        j == 0 ? path.move(to: pt) : path.addLine(to: pt)
                    }
                    // as orlas da fita brilham mais, como seda
                    let a = p.opFio * f.op * (0.25 + 0.75 * pow(abs(u) * 2, 2.5))
                    ctx.stroke(path, with: .linearGradient(Gradient(colors: p.ouro.map { $0.opacity(a) }),
                                                           startPoint: CGPoint(x: 0, y: H), endPoint: CGPoint(x: W, y: 0)),
                               lineWidth: 1.3 * W / 2880)
                }
            }

            // poeira de luz
            var g = Gerador(s: 7)
            for _ in 0..<160 {
                let x = g.n(), y = 0.35 + g.n() * 0.6, r = (0.6 + g.n() * 2.2) * W / 2880
                var d = ctx; d.addFilter(.blur(radius: r * 1.5))
                d.fill(Path(ellipseIn: CGRect(x: x * W, y: y * H, width: r * 2, height: r * 2)), with: .color(p.ouro[3].opacity(0.25 + g.n() * 0.5)))
            }
            // grão
            var gr = Gerador(s: 42)
            for _ in 0..<90000 {
                let x = gr.n() * W, y = gr.n() * H
                ctx.fill(Path(CGRect(x: x, y: y, width: 1, height: 1)), with: .color(p.grao.opacity(gr.n() * 0.05)))
            }
        }
        .frame(width: w, height: h)
    }
}

// MARK: - Capa do README: o papel de seda, o ícone, o título e três ecrãs.
let pasta = CommandLine.arguments[1]   // pasta com os screenshots
let icone = NSImage(contentsOfFile: CommandLine.arguments[2])!
let saida = CommandLine.arguments[3]

struct Telefone: View {
    let img: NSImage; let largura: CGFloat
    var body: some View {
        Image(nsImage: img).resizable().scaledToFit()
            .frame(width: largura)
            .clipShape(RoundedRectangle(cornerRadius: largura * 0.135, style: .continuous))
            .padding(largura * 0.028)
            .background(RoundedRectangle(cornerRadius: largura * 0.16, style: .continuous).fill(Color(white: 0.08)))
            .overlay(RoundedRectangle(cornerRadius: largura * 0.16, style: .continuous).strokeBorder(Color(white: 0.35), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.28), radius: 40, y: 26)
    }
}

struct Capa: View {
    let p: Paleta; let escuro: Bool
    func ecra(_ n: String) -> NSImage { NSImage(contentsOfFile: "\(pasta)/\(n).png")! }
    var tinta: Color { escuro ? c(0xF2F0EB) : c(0x302B24) }
    var suave: Color { escuro ? c(0xC9BFAE) : c(0x6E6457) }
    var body: some View {
        ZStack {
            Papel(p: p, w: 2400, h: 1200)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 26) {
                    Image(nsImage: icone).resizable().frame(width: 150, height: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                        .shadow(color: .black.opacity(0.18), radius: 18, y: 10)
                    Text("Lume").font(.system(size: 132, weight: .semibold)).foregroundStyle(tinta).tracking(-3)
                    Text("Diz o que gastaste.\nA Lume faz o resto.").font(.system(size: 50, weight: .medium)).foregroundStyle(tinta.opacity(0.88)).lineSpacing(6)
                    Text("Finanças pessoais para iPhone · SwiftUI · SwiftData · Sem servidores")
                        .font(.system(size: 26, weight: .regular)).foregroundStyle(suave)
                }
                .padding(.leading, 140)
                Spacer()
                ZStack {
                    Telefone(img: ecra("descobrir"), largura: 330).rotationEffect(.degrees(-7)).offset(x: -290, y: 50)
                    Telefone(img: ecra("lumi-inicio"), largura: 330).rotationEffect(.degrees(7)).offset(x: 290, y: 50)
                    Telefone(img: ecra("hoje"), largura: 370).offset(y: -10)
                }
                .frame(width: 1050)
                .padding(.trailing, 90)
            }
        }
        .frame(width: 2400, height: 1200)
        .environment(\.colorScheme, escuro ? .dark : .light)
    }
}

MainActor.assumeIsolated {
    let escuro = saida.contains("escuro")
    let r = ImageRenderer(content: Capa(p: escuro ? escuro_ : claro, escuro: escuro)); r.scale = 1
    let rep = NSBitmapImageRep(cgImage: r.cgImage!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: saida))
    print(saida)
}

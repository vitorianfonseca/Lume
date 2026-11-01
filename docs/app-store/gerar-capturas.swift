// As imagens da App Store (6,9", 1320 × 2868): uma frase por cima e o ecrã
// num iPhone, sobre o creme dourado da Lume.
//
// uso: swift docs/app-store/gerar-capturas.swift <pasta-com-screenshots> <pt-PT|en-US> <pasta-de-saida>
// Os screenshots vêm de docs/ferramentas/capturar.sh (claro).
import AppKit
import SwiftUI

let pasta = CommandLine.arguments[1]
let lingua = CommandLine.arguments[2]
let saida = CommandLine.arguments[3]

/// (ecrã, frase em pt-PT, frase em en-US) — a mesma ordem de metadados.md.
let imagens: [(String, String, String)] = [
    ("hoje", "Sabe quanto podes\ngastar hoje", "Know what you can\nspend today"),
    ("registar", "Diz o que gastaste.\nJá está.", "Say what you spent.\nDone."),
    ("descobrir", "Descobre apoios\nque te escapam", "Find money\nyou're missing"),
    ("planear-orcamentos", "Um mês planeado\nnum gesto", "Plan your month\nin one gesture"),
    ("lumi-inicio", "Pergunta à Lumi\nonde poupar", "Ask Lumi\nwhere to save"),
    ("perfil", "Sem conta. Sem anúncios.\nSó teu.", "No account. No ads.\nJust yours."),
]

func cor(_ h: UInt32) -> Color {
    Color(red: Double((h >> 16) & 255) / 255, green: Double((h >> 8) & 255) / 255, blue: Double(h & 255) / 255)
}

struct Captura: View {
    let ecra: NSImage
    let frase: String

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [cor(0xFBF6EC), cor(0xF3E6CC)], startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(cor(0xFFDDA0).opacity(0.55))
                .frame(width: 1500, height: 1500)
                .blur(radius: 220)
                .offset(y: 1500)

            VStack(spacing: 90) {
                Text(frase)
                    .font(.system(size: 104, weight: .semibold))
                    .tracking(-2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(cor(0x302B24))
                    .lineSpacing(4)
                    .padding(.top, 190)

                Image(nsImage: ecra)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 1010)
                    .clipShape(RoundedRectangle(cornerRadius: 128, style: .continuous))
                    .padding(26)
                    .background(RoundedRectangle(cornerRadius: 152, style: .continuous).fill(cor(0x141312)))
                    .overlay(RoundedRectangle(cornerRadius: 152, style: .continuous).strokeBorder(cor(0x5A5651), lineWidth: 3))
                    .shadow(color: cor(0x8E641F).opacity(0.28), radius: 60, y: 40)
            }
        }
        .frame(width: 1320, height: 2868)
        .clipped()
    }
}

MainActor.assumeIsolated {
    try? FileManager.default.createDirectory(atPath: saida, withIntermediateDirectories: true)
    for (indice, (nome, pt, en)) in imagens.enumerated() {
        guard let ecra = NSImage(contentsOfFile: "\(pasta)/\(nome).png") else { print("falta \(nome).png"); continue }
        let r = ImageRenderer(content: Captura(ecra: ecra, frase: lingua.hasPrefix("pt") ? pt : en))
        r.scale = 1
        guard let imagem = r.cgImage,
              let dados = NSBitmapImageRep(cgImage: imagem).representation(using: .jpeg, properties: [.compressionFactor: 0.9])
        else { continue }
        let ficheiro = "\(saida)/\(indice + 1)-\(nome).jpg"
        try! dados.write(to: URL(fileURLWithPath: ficheiro))
        print(ficheiro, imagem.width, "×", imagem.height)
    }
}

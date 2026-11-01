"""Gera as páginas legais do site a partir de docs/legal/*.md.

uso: python3 -I site/gerar.py
O texto vive só nos .md; o site é o mesmo texto com o estilo da Lume.
Percebe o Markdown que os documentos usam: títulos, parágrafos, listas,
tabelas, citações, negrito, itálico, código e ligações.
"""
import html
import pathlib
import re

RAIZ = pathlib.Path(__file__).resolve().parent
LEGAL = RAIZ.parent / "docs" / "legal"


def em_linha(texto: str) -> str:
    texto = html.escape(texto, quote=False)
    texto = re.sub(r"`([^`]+)`", r"<code>\1</code>", texto)
    texto = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", texto)
    texto = re.sub(r"(?<!\*)\*([^*]+)\*(?!\*)", r"<em>\1</em>", texto)

    def ligacao(m):
        alvo = m[2].replace(".md", ".html")
        externa = alvo.startswith("http")
        extra = ' target="_blank" rel="noopener"' if externa else ""
        return f'<a href="{alvo}"{extra}>{m[1]}</a>'

    return re.sub(r"\[([^\]]+)\]\(([^)]+)\)", ligacao, texto)


def converter(md: str) -> str:
    saida, lista, tabela, citacao, paragrafo = [], None, [], [], []

    def fechar():
        nonlocal lista
        if paragrafo:
            saida.append(f"<p>{em_linha(' '.join(paragrafo))}</p>")
            paragrafo.clear()
        if lista:
            saida.append(f"</{lista}>")
            lista = None
        if tabela:
            linhas = [[c.strip() for c in l.strip("|").split("|")] for l in tabela if not re.match(r"^\|[-| :]+\|$", l)]
            cab, *corpo = linhas
            partes = ["<div class=\"tabela\"><table><thead><tr>"]
            partes += [f"<th>{em_linha(c)}</th>" for c in cab]
            partes.append("</tr></thead><tbody>")
            for l in corpo:
                partes.append("<tr>" + "".join(f"<td>{em_linha(c)}</td>" for c in l) + "</tr>")
            partes.append("</tbody></table></div>")
            saida.append("".join(partes))
            tabela.clear()
        if citacao:
            saida.append(f"<blockquote><p>{em_linha(' '.join(citacao))}</p></blockquote>")
            citacao.clear()

    for linha in md.splitlines():
        if not linha.strip():
            fechar()
            continue
        if linha.startswith("|"):
            if not tabela:
                fechar()
            tabela.append(linha)
            continue
        if linha.startswith("> "):
            citacao.append(linha[2:])
            continue
        if linha.strip() == "---":
            fechar()
            saida.append('<hr id="en">')
            continue
        m = re.match(r"^(#{1,3}) (.*)", linha)
        if m:
            fechar()
            nivel = len(m[1])
            saida.append(f"<h{nivel}>{em_linha(m[2])}</h{nivel}>")
            continue
        m = re.match(r"^(\d+\.|-) (.*)", linha)
        if m:
            if paragrafo:
                fechar()
            tipo = "ol" if m[1][0].isdigit() else "ul"
            if lista != tipo:
                fechar()
                saida.append(f"<{tipo}>")
                lista = tipo
            saida.append(f"<li>{em_linha(m[2])}</li>")
            continue
        if lista and linha.startswith("   "):
            saida[-1] = saida[-1][:-5] + " " + em_linha(linha.strip()) + "</li>"
            continue
        paragrafo.append(linha.strip())
    fechar()
    return "\n".join(saida)


MOLDE = (RAIZ / "molde.html").read_text(encoding="utf-8")

for nome, titulo in [("privacidade", "Privacidade"), ("termos", "Termos")]:
    corpo = converter((LEGAL / f"{nome}.md").read_text(encoding="utf-8"))
    pagina = MOLDE.replace("{{TITULO}}", f"{titulo} · Lume").replace("{{CORPO}}", corpo)
    (RAIZ / f"{nome}.html").write_text(pagina, encoding="utf-8")
    print(f"site/{nome}.html")

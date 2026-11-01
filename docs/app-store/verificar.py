"""Confirma os limites de caracteres da App Store em metadados.md.

uso: python3 docs/app-store/verificar.py
Lê cada campo (um título em negrito seguido de um bloco ```) e compara com
o limite entre parênteses no título. Sai com erro se algum passar.
"""
import pathlib
import re
import sys

ficheiro = pathlib.Path(__file__).with_name("metadados.md")
texto = ficheiro.read_text(encoding="utf-8")

campo = re.compile(r"\*\*(?P<nome>[^*]+)\*\* \((?P<limite>\d+)\)\n```\n(?P<valor>.*?)\n```", re.S)
seccao = ""
falhas = 0
for linha_seccao, bloco in re.findall(r"(^## [^\n]+$)|(\*\*[^*]+\*\* \(\d+\)\n```\n.*?\n```)", texto, re.M | re.S):
    if linha_seccao:
        seccao = linha_seccao[3:]
        continue
    m = campo.match(bloco)
    nome, limite, valor = m["nome"], int(m["limite"]), m["valor"]
    tamanho = len(valor)
    estado = "ok" if tamanho <= limite else "PASSA"
    if nome.startswith("Palavras") or nome == "Keywords":
        if ", " in valor:
            estado = "ESPAÇOS"  # a Apple conta os espaços: separar só com vírgulas
    if estado != "ok":
        falhas += 1
    print(f"{estado:7} {seccao:22} {nome:24} {tamanho:5}/{limite}")

sys.exit(1 if falhas else 0)

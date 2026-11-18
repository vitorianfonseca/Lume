# Gera Lume/Recursos/PacotePT.en.json: o mesmo pacote de Portugal, com os
# textos que o utilizador lê em inglês. Ids, condições, parâmetros, datas e
# fontes ficam iguais; só muda o texto.
# Correr da raiz do repositório, depois de gerar_pt.py:
#   python3 -I docs/pacotes/traduzir_en.py
# As traduções estão em docs/pacotes/PT-en.json (português -> inglês).
# Uma frase nova no pacote PT sem tradução faz o script falhar de propósito.

import json

SALTAR = {"fontes", "condicao", "futuro", "mostrarSe", "parametros",
          "id", "tema", "tipo", "estado", "revistoEm", "validaAte", "pais",
          "mes", "url", "maximo", "periodo"}
SECCOES = ("perguntas", "direitos", "verificacoes", "prazos", "guias")

with open("Lume/Recursos/PacotePT.json", encoding="utf8") as f:
    pacote = json.load(f)
with open("docs/pacotes/PT-en.json", encoding="utf8") as f:
    traducoes = json.load(f)

em_falta = []


def traduzir(o):
    if isinstance(o, dict):
        return {k: (v if k in SALTAR else traduzir(v)) for k, v in o.items()}
    if isinstance(o, list):
        return [traduzir(v) for v in o]
    if isinstance(o, str):
        if o not in traducoes:
            em_falta.append(o)
            return o
        return traducoes[o]
    return o


for seccao in SECCOES:
    pacote[seccao] = traduzir(pacote[seccao])

if em_falta:
    raise SystemExit("Sem tradução:\n" + "\n".join(sorted(set(em_falta))))

with open("Lume/Recursos/PacotePT.en.json", "w", encoding="utf8") as f:
    json.dump(pacote, f, ensure_ascii=False, indent=2)
    f.write("\n")
print("PacotePT.en.json gerado")

# Pacote PT — registo de verificação

Revisto a 2026-10-25 · válido até 2026-12-31 · gerado por `docs/pacotes/gerar_pt.py`
(`python3 docs/pacotes/gerar_pt.py` reescreve `Lume/Recursos/PacotePT.json`).

Regra da casa: só entra como `confirmada` o que foi lido numa fonte oficial
(Portal das Finanças, Segurança Social, Diário da República, Portal da
Habitação, Banco de Portugal, IGCP, IEFP, ERSE, ANACOM, gov.pt, europa.eu).
O teste `PacotePTTests` falha se uma regra confirmada não tiver fonte destes domínios.

## Parâmetros 2026

| Parâmetro | Valor | Fonte |
|---|---|---|
| IAS | 537,13 € | portugal.gov.pt — "O que muda em 2026" |
| Escalões do IRS | 8 342 / 12 587 / 17 838 / 23 089 / 29 397 / 43 090 / 46 566 / 86 634 € — 12,5% a 48% | CIRS art. 68.º |
| Deduções | gerais 35% (250 €), saúde 15% (1 000 €), educação 30% (800 €), rendas 15% (900 € em 2026) | CIRS arts. 78.º-B a 78.º-E |
| IVA por fatura | 15% do IVA, até 250 € → 1,73% da despesa com IVA a 13% | CIRS art. 78.º-F |
| PPR | 20%; teto 400/350/300 € (pacote usa 300 €) | EBF art. 21.º |
| Coeficiente de serviços | 0,75 | CIRS art. 31.º |
| Seg. Social independentes | 21,4% sobre 70% | Guia Prático 1009 |
| IRC | 19%; PME 15% até 50 000 € | CIRC art. 87.º |
| IMT Jovem | isenção total até 330 539 €, parcial até 660 982 €, até aos 35 anos | CIMT art. 9.º; folheto "imóveis" (OE 2026) |

## Direitos, verificações, prazos e guias

Cada entrada do JSON traz as suas fontes. Notas do que foi decidido ao ler:

- **Porta 65 Jovem** — o DL 38/2023 diz "menos de 35 anos" (casal: um até 37); o Portal da Habitação e o gov.pt divergem entre si. Seguimos a lei. Estimativa: 50% da renda máxima de um T1 em Lisboa (1 006 €).
- **Porta 65+** — só se pergunta a via monoparental; a quebra de rendimento de 20% fica no texto.
- **Abono de família** — o escalão depende do rendimento do agregado a dividir pelos filhos + 1; o questionário só pergunta o rendimento pessoal, por isso a condição usa até 1 500 €/mês como aproximação e o texto avisa.
- **Tarifas sociais** — automáticas para quem recebe abono ou subsídio de desemprego; a via só por rendimento não se calcula.
- **Garantia pública** — contratos até 31/12/2026; sem prorrogação oficial encontrada a 25/10/2026.
- **Regressar (IEFP)** — valores de 2025 na ficha; o pacote mostra 7 × IAS 2026 = 3 759,91 €.
- **Trabalhador-estudante** (6/11/2026) — Código do Trabalho, art. 89.º a 96.º, lido na PGDL. Só com contrato (o "sem contrato, não declarado" fica de fora). A dispensa para aulas do art. 90.º, n.º 3, só existe a partir de 20 horas semanais; as faltas para provas (art. 91.º) são o dia da prova e o anterior, até 4 dias por disciplina.

## Fora do pacote (sem fonte oficial suficiente)

- Limite em euros da bolsa do ensino superior 2026/27 (só a regra de 23 × IAS, em texto não oficial).
- Tarifa social da água (depende de cada município; comunicado de 2017).
- Mudar de seguro de vida a meio do crédito sem subir o spread (página do BdP inacessível).
- Dedução por incapacidade ≥ 60% (não pesquisada).

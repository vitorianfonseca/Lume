# Gera Lume/Recursos/PacotePT.json a partir destas listas.
# Correr da raiz do repositório:  python3 docs/pacotes/gerar_pt.py
# Cada regra "confirmada" tem pelo menos uma fonte oficial; o registo do que
# foi verificado, e onde, está em docs/pacotes/PT-fontes.md.

import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from perguntas_pt import PERGUNTAS  # noqa: E402

REVISTO = "2026-10-25"
VALIDA = "2026-12-31"

# MARK: - Fontes

PF = "https://info.portaldasfinancas.gov.pt/pt"
CIRS = PF + "/informacao_fiscal/codigos_tributarios/cirs_rep/Pages/"


def f(titulo, url):
    return {"titulo": titulo, "url": url}


F = {
    "irs68": f("CIRS, art. 68.º — Taxas gerais", CIRS + "irs68.aspx"),
    "irs78b": f("CIRS, art. 78.º-B — Despesas gerais familiares", CIRS + "irs78b.aspx"),
    "irs78c": f("CIRS, art. 78.º-C — Despesas de saúde", CIRS + "irs78c.aspx"),
    "irs78d": f("CIRS, art. 78.º-D — Despesas de educação", CIRS + "irs78d.aspx"),
    "irs78e": f("CIRS, art. 78.º-E — Encargos com imóveis", CIRS + "irs78e.aspx"),
    "irs78f": f("CIRS, art. 78.º-F — IVA por exigência de fatura", CIRS + "irs78f.aspx"),
    "irs12a": f("CIRS, art. 12.º-A — Regressar", CIRS + "irs12a.aspx"),
    "irs12b": f("CIRS, art. 12.º-B — IRS Jovem", CIRS + "irs12b.aspx"),
    "irs31": f("CIRS, art. 31.º — Regime simplificado", CIRS + "irs31.aspx"),
    "irs60": f("CIRS, art. 60.º — Prazo de entrega", CIRS + "irs60.aspx"),
    "irs140": f("CIRS, art. 140.º — Reclamação", CIRS + "irs140.aspx"),
    "irc87": f("CIRC, art. 87.º — Taxas", PF + "/informacao_fiscal/codigos_tributarios/CIRC_2R/Pages/irc87.aspx"),
    "ebf21": f("EBF, art. 21.º — PPR", PF + "/informacao_fiscal/codigos_tributarios/bf_rep/pages/ebf-artigo-21-ordm-.aspx"),
    "cppt59": f("CPPT, art. 59.º — Declaração de substituição", PF + "/informacao_fiscal/codigos_tributarios/cppt/Pages/cppt59.aspx"),
    "cppt70": f("CPPT, art. 70.º — Reclamação graciosa", PF + "/informacao_fiscal/codigos_tributarios/cppt/Pages/cppt70.aspx"),
    "lgt78": f("LGT, art. 78.º — Revisão", PF + "/informacao_fiscal/codigos_tributarios/lgt/Pages/lgt78.aspx"),
    "prazosIRS": f("Portal das Finanças — Principais prazos do IRS",
                   PF + "/apoio_contribuinte/Folhetos_informativos/Documents/IRS_2025_Principais_prazos_2026.pdf"),
    "efatura": f("Portal das Finanças — Faturas pendentes no e-Fatura",
                 PF + "/apoio_contribuinte/questoes_frequentes/Pages/faqs-00357.aspx"),
    "anexoJ": f("Portal das Finanças — Anexo J", PF + "/apoio_contribuinte/questoes_frequentes/Pages/faqs-00653.aspx"),
    "imi": f("Portal das Finanças — Pagamento do IMI", PF + "/apoio_contribuinte/questoes_frequentes/pages/faqs-00493.aspx"),
    "cimt": f("Código do IMT (art. 9.º)",
              PF + "/informacao_fiscal/codigos_tributarios/Cod_download/Documents/CIMT.pdf"),
    "imoveis": f("Portal das Finanças — Folheto: imóveis",
                 PF + "/apoio_contribuinte/Folhetos_informativos/Documents/Direitos_deveres_imoveis.pdf"),
    "contrato": f("Portal das Finanças — Contrato de arrendamento",
                  PF + "/apoio_ao_contribuinte/Cidadaos/Casa_e_propriedades/Arrendamento/Contrato%20urbano/Paginas/default.aspx"),
    "phishing": f("Portal das Finanças — Alerta de segurança",
                  PF + "/destaques/Paginas/alerta-segurtanca-20260202.aspx"),
    "ias": f("Governo — O que muda em 2026", "https://www.portugal.gov.pt/pt/gc25/comunicacao/noticia?i=o-que-muda-em-2026"),
    "dl38": f("Decreto-Lei 38/2023 — Porta 65", "https://files.dre.pt/1s/2023/05/10300/0001500046.pdf"),
    "p346": f("Portaria 346-A/2023 — Porta 65 Jovem", "https://files.diariodarepublica.pt/1s/2023/11/21801/0000200022.pdf"),
    "porta65": f("Portal da Habitação — Porta 65 Jovem", "https://www.portaldahabitacao.pt/porta-65-jovem1"),
    "porta65mais": f("Portal da Habitação — Porta 65+", "https://www.portaldahabitacao.pt/porta-65mais"),
    "rma": f("Portal da Habitação — Rendas máximas 2026",
             "https://www.portaldahabitacao.pt/documents/20126/35882/RendasMaximas_2026.pdf/6c3a95b2-2358-65b5-f29e-6104fdefdda4?t=1773914188716"),
    "dl44": f("Decreto-Lei 44/2024 — Garantia pública", "https://files.diariodarepublica.pt/1s/2024/07/13200/0000300004.pdf"),
    "p236": f("Portaria 236-A/2024 — Garantia pública", "https://files.diariodarepublica.pt/gratuitos/1s/2024/09/18801.pdf"),
    "dl74": f("Decreto-Lei 74-A/2017 — Crédito à habitação", "https://files.diariodarepublica.pt/1s/2017/06/12001/0000200023.pdf"),
    "comprarCasa": f("ePortugal — Compra e venda de imóveis", "https://www.gov.pt/guias/compra-e-venda-de-imoveis-em-portugal-cidadaos-europeus"),
    "abono": f("Segurança Social — Guia do abono de família",
               "https://www.seg-social.pt/ptss/pssd/documento/cmc1z3qdt00j1kl2ya2677byz?dswid=-4399"),
    "preNatal": f("Segurança Social — Guia do abono pré-natal",
                  "https://www.seg-social.pt/ptss/pssd/documento/cmc20h6d800pqkl2y3q3ur06i?dswid=-6607"),
    "parental": f("Segurança Social — Guia do subsídio parental",
                  "https://www.seg-social.pt/ptss/pssd/documento/cmc1ynbn400fskl2y5g278wvp?dswid=-986"),
    "desemprego": f("Segurança Social — Guia do subsídio de desemprego",
                    "https://www.seg-social.pt/ptss/pssd/documento/cmc0debv9008agw2ys1kly9so?dswid=7396"),
    "independente": f("Segurança Social — Guia do trabalhador independente",
                      "https://sisscontent.seg-social.pt/documents/10152/14965/1009+Trabalhador+independente+-+novo+regime/87b6e00c-523d-4718-8a88-942ea804c18a"),
    "tarifaSocial": f("ERSE — Tarifa social de eletricidade e gás",
                      "https://www.erse.pt/media/xvtbbuq4/tarifa-social_eletricidade_gas_out2026_pt.pdf"),
    "tarifaInternet": f("ANACOM — Tarifa social de Internet", "https://www.anacom-consumidor.pt/faq-tarifa-social-de-internet-tsi"),
    "bolsa": f("Instituto para o Ensino Superior — Bolsas de estudo", "https://iesuperior.pt/bolsas-de-estudo/"),
    "portaria331": f("Portaria 331-B/2026 — Bolsas de estudo", "https://wwwcdn.dges.gov.pt/sites/default/files/portaria_n._331_b_2026_1.pdf"),
    "passe": f("gov.pt — Passe gratuito até aos 23 anos", "https://www.gov.pt/noticias/jovens-ate-aos-23-anos-ja-podem-usar-passe-gratuito"),
    "regressar": f("IEFP — Apoio ao regresso de emigrantes",
                   "https://iefp.pt/documents/10181/9192203/Ficha+Sintese+Apoio+ao+Regresso+de+Emigrantes+a+Portugal_v.08-01-2025.pdf"),
    "talento": f("IEFP — Estágios +Talento", "https://www.iefp.pt/documents/10181/12835531/Ficha+Sintese+Estagios+Mais+Talento_v.05-02-2026.pdf"),
    "iniciar": f("IEFP — Estágios INICIAR", "https://www.iefp.pt/documents/10181/12835517/Ficha+Sintese+Estagios+INICIAR_16-07-2026.pdf"),
    "smb": f("Banco de Portugal — Serviços mínimos bancários",
             "https://www.bportugal.pt/sites/default/files/documents/2026-03/Contas_de_Servi%C3%A7os_M%C3%ADnimos_Banc%C3%A1rios_-_Evolu%C3%A7%C3%A3o_em_2025.pdf"),
    "bdc": f("Banco de Portugal — Base de Dados de Contas", "https://www.bportugal.pt/perguntas-frequentes/bdc"),
    "dl187": f("Decreto-Lei 187/70 — Depósitos abandonados", "https://diariodarepublica.pt/dr/detalhe/decreto-lei/187-1970-141856"),
    "igcp": f("IGCP — Habilitação de herdeiros", "https://www.igcp.pt/en/aforristas/habilitacao-de-herdeiros"),
    "voos": f("A sua Europa — Direitos dos passageiros aéreos",
              "https://europa.eu/youreurope/citizens/travel/passenger-rights/air/index_en.htm"),
    "devolucoes": f("A sua Europa — Devoluções", "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_en.htm"),
    "garantia": f("gov.pt — Garantia de produtos", "https://www.gov.pt/guias/garantia-de-produtos-comprados-em-portugal"),
    "reclamacoes": f("ASAE — Livro de reclamações", "https://www.asae.gov.pt/reclamacoes-e-denuncias/livro-de-reclamacoes.aspx"),
    "comissoes": f("Banco de Portugal — Novas regras das comissões",
                   "https://www.bportugal.pt/comunicado/comissoes-bancarias-com-novas-regras-partir-de-1-de-janeiro"),
    "comparador": f("Banco de Portugal — Comparar comissões",
                    "https://www.bportugal.pt/page/contas-de-pagamento-compare-online-comissoes-praticadas-por-todas-instituicoes-em-portugal"),
    "fidelizacao": f("ANACOM — Períodos de fidelização", "https://www.anacom-consumidor.pt/faq-periodos-de-fidelizacao"),
    "erse": f("ERSE — Mudança de comercializador",
              "https://www.erse.pt/consumidores-de-energia/destaques/mudanca-de-comercializador/"),
    "simuladorErse": f("ERSE — Simulador de preços", "https://www.erse.pt/simuladores/precos-de-energia/"),
    "burlas": f("Banco de Portugal — Evitar burlas",
                "https://www.bportugal.pt/page/utiliza-sites-de-compra-e-venda-de-artigos-usados-saiba-como-evitar-burlas"),
}


def fontes(*chaves):
    return [F[c] for c in chaves]


# MARK: - Condições

def igual(c, v): return {"igual": [c, v]}
def em(c, vs): return {"em": [c, vs]}
def menor(c, n): return {"menorQue": [c, str(n)]}
def maior_ou_igual(c, n): return {"maiorOuIgual": [c, str(n)]}
def sim(c): return {"verdadeiro": c}
def todas(*cs): return {"todas": list(cs)}
def alguma(*cs): return {"alguma": list(cs)}
def nao(c): return {"nao": c}


RESIDENTE = sim("residenteEmPortugal")
ATE_35 = menor("idade", 36)  # "até aos 35 anos" inclusive
TRABALHA = em("situacao", ["contaDeOutrem", "contaPropria"])
# O apoio ao regresso do IEFP é para o continente; os Açores e a Madeira têm os seus.
CONTINENTE = nao(em("distrito", ["acores", "madeira"]))
ARRENDA = igual("habitacao", "arrendada")
CASA_PROPRIA = em("habitacao", ["propria", "creditoHabitacao"])
# O mesmo ramo da pergunta "primeiraHabitacao": uma resposta antiga não conta.
SEM_CASA = em("habitacao", ["pais", "arrendada"])
RENDIMENTO_BAIXO = em("rendimentoMensalEscalao", ["ate870", "870a1000", "1000a1500"])
# Quem recebe abono ou subsídio de desemprego tem as tarifas sociais.
PRESTACAO_SOCIAL = alguma(igual("situacao", "desempregado"),
                          todas(sim("temDependentes"), igual("rendimentoMensalEscalao", "ate870")))


def estimativa(maximo, periodo):
    return {"maximo": str(maximo), "periodo": periodo}


def regra(d, fontes_, estado="confirmada"):
    d["fontes"] = fontes_
    d["revistoEm"] = REVISTO
    d["validaAte"] = VALIDA
    d["estado"] = estado
    return d


# MARK: - Parâmetros (2026)

ESCALOES = [("8342", "0.125"), ("12587", "0.157"), ("17838", "0.212"), ("23089", "0.241"),
            ("29397", "0.311"), ("43090", "0.349"), ("46566", "0.431"), ("86634", "0.446"), (None, "0.48")]

PARAMETROS = {
    "ias": "537.13",
    "atividade.coeficienteServicos": "0.75",
    "ss.independente.baseIncidencia": "0.70",
    "ss.independente.taxa": "0.214",
    "irc.taxaPME": "0.15",
    "irc.limitePME": "50000",
    "irc.taxaNormal": "0.19",
    "imt.jovem.limiteIsencaoTotal": "330539",
    "imt.jovem.limiteIsencaoParcial": "660982",
    "imt.jovem.idadeMaxima": "35",
    "irs.gerais.taxa": "0.35", "irs.gerais.teto": "250",
    "irs.saude.taxa": "0.15", "irs.saude.teto": "1000",
    "irs.educacao.taxa": "0.30", "irs.educacao.teto": "800",
    "irs.rendas.taxa": "0.15", "irs.rendas.teto": "900",
    # A lei dá 15% do IVA suportado; sobre a despesa (IVA de 13% incluído, o
    # da restauração) isso dá cerca de 1,73%.
    "irs.ivaFatura.taxa": "0.0173", "irs.ivaFatura.teto": "250",
    # O teto do PPR é 400 € abaixo dos 35 anos, 350 € dos 35 aos 50 e 300 €
    # depois. A app escolhe pela idade; sem idade, fica o mais baixo.
    "irs.ppr.taxa": "0.20", "irs.ppr.teto": "300",
    "irs.ppr.teto.menos35": "400", "irs.ppr.teto.ate50": "350",
}
for n, (limite, taxa) in enumerate(ESCALOES, start=1):
    if limite:
        PARAMETROS[f"irs.escalao.{n}.limite"] = limite
    PARAMETROS[f"irs.escalao.{n}.taxa"] = taxa

# MARK: - Direitos

DIREITOS = [
    regra({
        "id": "irsJovem", "tema": "irs", "titulo": "IRS Jovem",
        "resumo": "Até aos 35 anos, os primeiros 10 anos de salário ou recibos verdes pagam menos IRS: "
                  "isenção de 100% no 1.º ano, 75% do 2.º ao 4.º, 50% do 5.º ao 7.º e 25% do 8.º ao 10.º, "
                  "até 55 vezes o IAS por ano. Não podes ser dependente dos teus pais no IRS.",
        "condicao": todas(ATE_35, RESIDENTE, TRABALHA),
        "futuro": todas(ATE_35, igual("situacao", "estudante")),
        "futuroTexto": "Quando começares a trabalhar, os primeiros anos pagam menos IRS.",
        "passos": ["Na declaração de IRS, no Anexo A ou B, indica que optas pelo IRS Jovem.",
                   "Indica o ano em que começaste a trabalhar.",
                   "Confirma na simulação que o rendimento isento aparece."],
        "prazo": "Escolhe-se em cada declaração de IRS, entre 1 de abril e 30 de junho.",
    }, fontes("irs12b", "ias")),
    regra({
        "id": "porta65Jovem", "tema": "casa", "titulo": "Porta 65 Jovem",
        "resumo": "Um apoio mensal à renda para quem tem pelo menos 18 anos e ainda não fez 35 (num casal, um pode ter até 37). "
                  "Paga uma parte da renda — até 50% no primeiro ano — se a renda não passar o máximo do teu "
                  "concelho e não for mais de 60% do rendimento da casa.",
        "condicao": todas(maior_ou_igual("idade", 18), menor("idade", 35), RESIDENTE, ARRENDA, sim("contratoRegistado")),
        "quase": [{"condicao": todas(maior_ou_igual("idade", 18), menor("idade", 35), RESIDENTE, ARRENDA, nao(sim("contratoRegistado"))),
                   "passoEmFalta": "o contrato tem de estar registado nas Finanças"}],
        "futuro": todas(maior_ou_igual("idade", 18), menor("idade", 35), igual("habitacao", "pais")),
        "futuroTexto": "Quando arrendares casa, a renda pode ter apoio.",
        "estimativa": estimativa("503", "mes"),
        "passos": ["Confirma no Portal da Habitação a renda máxima do teu concelho.",
                   "Candidata-te no Portal da Habitação (as candidaturas estão sempre abertas).",
                   "Renova todos os anos, até 3 meses antes do fim do apoio."],
        "documentos": ["Contrato de arrendamento registado nas Finanças", "Últimas declarações de IRS do agregado"],
        "prazo": "Cada aprovação dura 12 meses; o apoio vai até 5 anos.",
    }, fontes("porta65", "dl38", "p346", "rma")),
    regra({
        "id": "porta65Mais", "tema": "casa", "titulo": "Porta 65+",
        "resumo": "Apoio à renda sem limite de idade para famílias monoparentais ou para quem perdeu mais de 20% "
                  "do rendimento. Paga a parte da renda acima de 35% do rendimento no primeiro ano.",
        "condicao": todas(RESIDENTE, ARRENDA, sim("contratoRegistado"), sim("temDependentes"),
                          em("estadoCivil", ["solteiro", "divorciado", "viuvo"])),
        "passos": ["Candidata-te no Portal da Habitação.", "Junta a prova do rendimento do agregado."],
        "documentos": ["Contrato de arrendamento registado nas Finanças"],
        "prazo": "Cada aprovação dura 12 meses; o apoio vai até 5 anos. Não acumula com o Porta 65 Jovem.",
    }, fontes("porta65mais", "dl38")),
    regra({
        "id": "imtJovem", "tema": "casa", "titulo": "IMT e Imposto do Selo isentos na primeira casa",
        "resumo": "Até aos 35 anos, na compra da primeira casa para morar, não pagas IMT até 330 539 € "
                  "(e pagas só parte até 660 982 €), e o Imposto do Selo baixa até 2 644,31 €.",
        "condicao": todas(ATE_35, RESIDENTE, SEM_CASA, sim("primeiraHabitacao")),
        "estimativa": estimativa("2644.31", "unico"),
        "passos": ["Não podes ser dependente no IRS no ano da compra.",
                   "Pede a isenção antes da escritura, ao liquidar o IMT no Portal das Finanças.",
                   "Muda a morada para a casa nos 6 meses seguintes."],
        "prazo": "Perdes a isenção se a casa não for a tua morada em 6 meses ou se a arrendares nos 6 anos seguintes.",
    }, fontes("cimt", "imoveis")),
    regra({
        "id": "garantiaPublica", "tema": "casa", "titulo": "Garantia pública no crédito à habitação",
        "resumo": "Entre os 18 e os 35 anos, o Estado garante até 15% do preço da primeira casa (até 450 000 €), "
                  "para o banco poder financiar até 100%.",
        "condicao": todas(maior_ou_igual("idade", 18), ATE_35, RESIDENTE, SEM_CASA, sim("primeiraHabitacao")),
        "passos": ["Pede a um banco aderente ao protocolo com a DGTF.",
                   "O teu rendimento não pode passar o 8.º escalão do IRS."],
        "prazo": "O contrato de crédito tem de ser assinado até 31 de dezembro de 2026.",
    }, fontes("dl44", "p236")),
    regra({
        "id": "deducaoRendas", "tema": "irs", "titulo": "Dedução das rendas no IRS",
        "resumo": "15% das rendas da casa onde moras descontam no IRS, até 900 € em 2026.",
        "condicao": todas(RESIDENTE, ARRENDA),
        "estimativa": estimativa("900", "ano"),
        "passos": ["Confirma no e-Fatura que os recibos de renda aparecem.",
                   "Se o senhorio não passa recibos eletrónicos, declara a renda no Anexo H."],
    }, fontes("irs78e")),
    regra({
        "id": "deducaoPPR", "tema": "poupar", "titulo": "Dedução do PPR no IRS",
        "resumo": "20% do que pões no PPR desconta no IRS: até 400 € abaixo dos 35 anos, 350 € dos 35 aos 50 e 300 € depois.",
        "condicao": sim("temPPR"),
        "estimativa": estimativa("400", "ano"),
        "passos": ["Pede à seguradora ou ao banco a declaração das entregas do ano.",
                   "Confirma que aparece na declaração de IRS (Anexo H)."],
        "prazo": "Contam as entregas feitas até 31 de dezembro.",
    }, fontes("ebf21")),
    regra({
        "id": "regressarIRS", "tema": "irs", "titulo": "Regressar: metade do rendimento sem IRS",
        "resumo": "Se voltaste a ser residente depois de 5 anos fora, só metade do salário ou dos recibos verdes "
                  "paga IRS durante 5 anos.",
        "condicao": todas(sim("regressouDoEstrangeiro"), RESIDENTE, TRABALHA),
        "passos": ["Na declaração de IRS, indica no Anexo A ou B que és abrangido pelo art. 12.º-A.",
                   "Não podes ter pedido o regime de residente não habitual."],
    }, fontes("irs12a")),
    regra({
        "id": "regressarIEFP", "tema": "trabalho", "titulo": "Apoio ao regresso de emigrantes",
        "resumo": "Quem viveu pelo menos 12 meses fora e voltou para trabalhar no continente pode receber até 7 vezes o IAS, "
                  "mais apoios para a viagem e a mudança.",
        "condicao": todas(sim("regressouDoEstrangeiro"), TRABALHA, CONTINENTE),
        "estimativa": estimativa("3759.91", "unico"),
        "passos": ["Candidata-te no portal do Programa Regressar.", "Junta o contrato de trabalho ou o início de atividade."],
        "prazo": "Para quem começa a trabalhar até ao fim do Programa Regressar (2026).",
    }, fontes("regressar")),
    regra({
        "id": "ssPrimeiroAno", "tema": "trabalho", "titulo": "Primeiro ano sem descontos para a Segurança Social",
        "resumo": "Quem abre atividade só começa a descontar no 12.º mês. Até lá, não pagas contribuições.",
        "condicao": todas(igual("situacao", "contaPropria"), sim("primeiroAnoDeAtividade")),
        "passos": ["Não precisas de pedir: é automático.",
                   "Começa já a pôr de lado: depois são 21,4% de 70% do que faturas."],
    }, fontes("independente")),
    regra({
        "id": "abono", "tema": "apoios", "titulo": "Abono de família",
        "resumo": "Um valor mensal por cada filho, conforme o rendimento do agregado: até 190,98 € por mês até aos 3 anos "
                  "(1.º escalão), e mais 50% para famílias monoparentais.",
        "condicao": todas(RESIDENTE, sim("temDependentes"), RENDIMENTO_BAIXO),
        "estimativa": estimativa("190.98", "mes"),
        "passos": ["Pede na Segurança Social Direta, em Família > Abono de família.",
                   "A partir dos 16 anos, entrega a prova escolar em julho."],
        "documentos": ["Cartão de Cidadão do filho", "IBAN"],
        "prazo": "Pede até 6 meses depois do nascimento; depois, só recebes a partir do mês seguinte ao pedido.",
    }, fontes("abono")),
    regra({
        "id": "subsidioDesemprego", "tema": "apoios", "titulo": "Subsídio de desemprego",
        "resumo": "65% do teu salário de referência, entre 537,13 € e 1 342,83 € por mês, se ficaste sem trabalho contra a "
                  "tua vontade e descontaste pelo menos 360 dias nos últimos 2 anos.",
        "condicao": todas(RESIDENTE, igual("situacao", "desempregado")),
        "estimativa": estimativa("1342.83", "mes"),
        "passos": ["Inscreve-te no centro de emprego (IEFP).", "Pede o subsídio na Segurança Social Direta."],
        "documentos": ["Declaração de situação de desemprego (dada pelo empregador)"],
        "prazo": "Tens 90 dias seguidos depois de ficar sem trabalho.",
    }, fontes("desemprego", "ias")),
    regra({
        "id": "tarifaSocialEnergia", "tema": "apoios", "titulo": "Tarifa social de luz e gás",
        "resumo": "Quem recebe abono, subsídio de desemprego ou outras prestações sociais tem desconto na luz (33,8%) "
                  "e no gás. É automático.",
        "condicao": todas(RESIDENTE, PRESTACAO_SOCIAL),
        "passos": ["Confirma na fatura que aparece \"tarifa social\".",
                   "Se não aparecer, fala com o comercializador: a DGEG confirma a tua situação."],
    }, fontes("tarifaSocial")),
    regra({
        "id": "tarifaSocialInternet", "tema": "apoios", "titulo": "Tarifa social de Internet",
        "resumo": "Internet em casa por 5 € + IVA por mês para quem recebe prestações sociais ou tem rendimentos baixos.",
        "condicao": todas(RESIDENTE, PRESTACAO_SOCIAL),
        "estimativa": estimativa("6.15", "mes"),
        "passos": ["Pede ao teu operador, com o nome, o NIF e a morada fiscal.",
                   "A ANACOM confirma com a Segurança Social e as Finanças; ativa em 10 dias."],
    }, fontes("tarifaInternet")),
    regra({
        "id": "passeSub23", "tema": "apoios", "titulo": "Passe gratuito até aos 23 anos",
        "resumo": "Transportes públicos gratuitos para quem tem até 23 anos, estudante ou não.",
        "condicao": todas(RESIDENTE, menor("idade", 24)),
        "passos": ["Pede o passe com o Cartão de Cidadão.", "Carrega-o nas apps Navegante ou Andante."],
    }, fontes("passe")),
    regra({
        "id": "bolsaEnsinoSuperior", "tema": "apoios", "titulo": "Bolsa de estudo do ensino superior",
        "resumo": "Uma bolsa para estudantes do superior com rendimento per capita do agregado até 23 vezes o IAS.",
        "condicao": todas(RESIDENTE, igual("situacao", "estudante"), maior_ou_igual("idade", 17)),
        "passos": ["Candidata-te na plataforma BeOn.", "Junta os rendimentos do agregado do ano anterior."],
        "prazo": "Em 2026/27: de 14 de agosto a 2 de outubro. Depois, até 31 de maio, com a bolsa reduzida.",
    }, fontes("bolsa", "portaria331")),
    regra({
        "id": "estagiosIEFP", "tema": "trabalho", "titulo": "Estágios profissionais do IEFP",
        "resumo": "Estágios de 6 meses pagos para desempregados até aos 35 anos: INICIAR (ensino secundário ou "
                  "profissional) e +Talento (licenciatura ou mais), com bolsa de 913 € a 1 397 € por mês.",
        "condicao": todas(igual("situacao", "desempregado"), ATE_35, maior_ou_igual("idade", 18)),
        "estimativa": estimativa("8379.24", "unico"),  # 6 meses × 1 396,54 €
        "passos": ["Inscreve-te no IEFP.", "Procura estágios no portal iefponline ou pede a uma empresa que te candidate."],
    }, fontes("iniciar", "talento")),
    regra({
        "id": "servicosMinimos", "tema": "contratos", "titulo": "Conta de serviços mínimos bancários",
        "resumo": "Se tens só uma conta, podes convertê-la numa conta de serviços mínimos: no máximo 5,37 € por ano, "
                  "com cartão de débito, homebanking e transferências.",
        "condicao": RESIDENTE,
        "passos": ["Pede ao teu banco para converter a conta.", "Não podes ter outra conta à ordem."],
    }, fontes("smb")),
]

# MARK: - Verificações (Recupera)

VERIFICACOES = [
    regra({"id": "contasEsquecidas", "titulo": "Contas bancárias esquecidas",
           "porque": "Contas paradas há 15 anos passam para o Estado. A Base de Dados de Contas mostra todas as contas "
                     "em teu nome, também as de familiares que morreram.",
           "comoVerificar": ["Entra no site do Banco de Portugal, em Base de Dados de Contas.",
                             "Usa as credenciais do Portal das Finanças ou o Cartão de Cidadão.",
                             "Compara a lista com as contas que conheces."]},
          fontes("bdc", "dl187")),
    regra({"id": "certificadosFamiliares", "titulo": "Certificados de Aforro de familiares",
           "porque": "Os certificados de quem morreu prescrevem para o Estado se ninguém os pedir.",
           "comoVerificar": ["Pede ao IGCP a informação com o Modelo 710.",
                             "Junta a habilitação de herdeiros."]},
          fontes("igcp")),
    regra({"id": "efaturaPendentes", "titulo": "Faturas pendentes no e-Fatura",
           "porque": "Faturas com mais de um setor ficam pendentes e não contam para as deduções até as classificares.",
           "comoVerificar": ["Entra em faturas.portaldasfinancas.gov.pt.", "Abre \"Faturas pendentes\" e escolhe o setor de cada uma."],
           "valorPossivel": estimativa("250", "ano")},
          fontes("efatura")),
    regra({"id": "irsCorrigir", "titulo": "IRS de anos anteriores",
           "porque": "Se te esqueceste de uma dedução, ainda podes corrigir: substituição, reclamação ou revisão até 4 anos.",
           "comoVerificar": ["No Portal das Finanças, abre as declarações dos últimos anos.",
                             "Procura deduções em falta (rendas, saúde, educação, dependentes).",
                             "Entrega uma declaração de substituição ou uma reclamação graciosa."]},
          fontes("cppt59", "cppt70", "irs140", "lgt78")),
    regra({"id": "voosAtrasados", "titulo": "Voos atrasados ou cancelados",
           "porque": "Um atraso de 3 horas ou mais à chegada, num voo da UE, pode dar 250 €, 400 € ou 600 € por pessoa.",
           "comoVerificar": ["Revê os voos dos últimos anos.", "Reclama à companhia; sem resposta em 2 meses, queixa-te à ANAC."],
           "valorPossivel": estimativa("600", "unico")},
          fontes("voos")),
    regra({"id": "comissoesBancarias", "titulo": "Comissões do banco",
           "porque": "Há bancos sem comissão de manutenção, e as transferências MB WAY são grátis até 30 € (150 € e 25 por mês).",
           "comoVerificar": ["Soma as comissões do último extrato.", "Compara no comparador do Banco de Portugal."]},
          fontes("comissoes", "comparador")),
    regra({"id": "fidelizacoes", "titulo": "Fidelizações de telecomunicações",
           "porque": "A fidelização tem no máximo 24 meses. Depois, podes mudar ou renegociar sem penalização.",
           "comoVerificar": ["Vê na fatura quando acaba a fidelização.", "Pede ofertas a outros operadores antes dessa data."]},
          fontes("fidelizacao")),
    regra({"id": "energia", "titulo": "Luz e gás mais baratos",
           "porque": "Mudar de comercializador é grátis e não precisa de técnico.",
           "comoVerificar": ["Abre o simulador da ERSE com a tua última fatura.", "Muda se poupares; o novo comercializador trata de tudo."]},
          fontes("erse", "simuladorErse")),
    regra({"id": "tarifaSocialFatura", "titulo": "Tarifa social na fatura da luz",
           "porque": "A tarifa social é automática, mas convém confirmar que aparece.",
           "mostrarSe": PRESTACAO_SOCIAL,
           "comoVerificar": ["Procura \"tarifa social\" na última fatura.", "Se não aparecer, pergunta ao comercializador."]},
          fontes("tarifaSocial")),
    regra({"id": "rendasComunicadas", "titulo": "Rendas no e-Fatura",
           "porque": "Se as rendas não aparecem nas Finanças, perdes até 900 € de dedução.",
           "mostrarSe": ARRENDA,
           "comoVerificar": ["Confirma no e-Fatura os recibos de renda do ano.", "Se faltarem, pede ao senhorio os recibos eletrónicos."],
           "valorPossivel": estimativa("900", "ano")},
          fontes("irs78e", "contrato")),
    regra({"id": "seguroDeVida", "titulo": "Seguro de vida do crédito à habitação",
           "porque": "O banco tem de aceitar um seguro de outra seguradora com a mesma cobertura — muitas vezes mais barato.",
           "mostrarSe": igual("habitacao", "creditoHabitacao"),
           "comoVerificar": ["Pede simulações a outras seguradoras com as mesmas coberturas.",
                             "Entrega a nova apólice ao banco."]},
          fontes("dl74")),
    regra({"id": "anexoJ", "titulo": "Corretora estrangeira no IRS",
           "porque": "Contas e investimentos fora de Portugal declaram-se no Anexo J, mesmo sem vendas.",
           "mostrarSe": sim("investeEmCorretoraEstrangeira"),
           "comoVerificar": ["Descarrega o relatório anual da corretora.", "Preenche o Anexo J com o IBAN e os rendimentos."]},
          fontes("anexoJ")),
    regra({"id": "garantias", "titulo": "Garantia de 3 anos",
           "porque": "Os produtos novos têm 3 anos de garantia. Uma avaria dentro desse prazo resolve-se sem custos.",
           "comoVerificar": ["Revê os aparelhos com avarias.", "Leva a fatura à loja e pede a reparação ou a troca."]},
          fontes("garantia")),
]

# MARK: - Prazos

def prazo(id, titulo, detalhe, tema, mes, fontes_, dia=None, ultimo=False, mostrar=None, ano=None):
    p = {"id": id, "titulo": titulo, "detalhe": detalhe, "tema": tema, "mes": mes}
    if dia:
        p["dia"] = dia
    if ano:
        p["ano"] = ano
    if ultimo:
        p["ultimoDiaDoMes"] = True
    if mostrar:
        p["mostrarSe"] = mostrar
    return regra(p, fontes_)


INDEPENDENTE = igual("situacao", "contaPropria")

PRAZOS = [
    prazo("efatura", "Validar as faturas no e-Fatura", "Até ao fim de fevereiro, para contarem nas deduções.",
          "irs", 2, fontes("efatura", "prazosIRS"), ultimo=True),
    prazo("irsAbre", "Começa a entrega do IRS", "Entre 1 de abril e 30 de junho.", "irs", 4, fontes("irs60"), dia=1),
    prazo("irsFecha", "Último dia para entregar o IRS", "Depois disto, há coima.", "irs", 6, fontes("irs60"), dia=30),
    prazo("imiMaio", "IMI: primeira prestação", "Até 100 €, paga-se tudo em maio.", "casa", 5, fontes("imi"),
          ultimo=True, mostrar=CASA_PROPRIA),
    prazo("imiAgosto", "IMI: prestação de agosto", "Só para IMI acima de 500 €.", "casa", 8, fontes("imi"),
          ultimo=True, mostrar=CASA_PROPRIA),
    prazo("imiNovembro", "IMI: última prestação", "Para IMI acima de 100 €.", "casa", 11, fontes("imi"),
          ultimo=True, mostrar=CASA_PROPRIA),
] + [
    prazo(f"ssTrimestral{mes}", "Declaração trimestral à Segurança Social",
          "O que faturaste nos últimos 3 meses, na Segurança Social Direta.", "trabalho", mes,
          fontes("independente"), ultimo=True, mostrar=INDEPENDENTE)
    for mes in (1, 4, 7, 10)
] + [
    prazo("bolsaEnsino", "Bolsa do ensino superior: fim do prazo", "Candidatura na plataforma BeOn.", "apoios", 10,
          fontes("bolsa", "portaria331"), dia=2, mostrar=igual("situacao", "estudante")),
    prazo("provaEscolar", "Prova escolar do abono", "Para filhos com 16 anos ou mais.", "apoios", 7,
          fontes("abono"), ultimo=True, mostrar=sim("temDependentes")),
    prazo("pprDezembro", "Reforçar o PPR", "As entregas até 31 de dezembro contam no IRS deste ano.", "poupar", 12,
          fontes("ebf21"), dia=31, mostrar=sim("temPPR")),
    prazo("garantiaPublica", "Garantia pública: último dia", "O crédito tem de ser assinado até 31 de dezembro de 2026.",
          "casa", 12, fontes("p236"), dia=31, mostrar=todas(ATE_35, SEM_CASA, sim("primeiraHabitacao")), ano=2026),
]

# MARK: - Guias

def guia(id, tema, titulo, resumo, seccoes, checklist, fontes_):
    return regra({"id": id, "tema": tema, "titulo": titulo, "resumo": resumo,
                  "seccoes": [{"titulo": t, "texto": x} for t, x in seccoes],
                  "checklist": checklist}, fontes_)


GUIAS = [
    guia("tarifasSociais", "apoios", "Tarifas sociais: luz, gás e internet",
         "Descontos automáticos para quem recebe prestações sociais.",
         [("Luz e gás", "33,8% de desconto na luz e cerca de 31% no gás, sem pedir: a DGEG cruza os dados."),
          ("Internet", "5 € + IVA por mês. Aqui tens de pedir ao operador.")],
         ["Confirma \"tarifa social\" na fatura da luz", "Pede a tarifa social de Internet ao operador"],
         fontes("tarifaSocial", "tarifaInternet")),
    guia("abonoPassoAPasso", "apoios", "Abono de família passo a passo",
         "O que é, quanto dá e como se pede.",
         [("Escalões", "O valor depende do rendimento do agregado a dividir pelo número de filhos mais um."),
          ("Quando", "Pede até 6 meses depois do nascimento para receber desde o início.")],
         ["Entra na Segurança Social Direta", "Pede o abono em Família", "Entrega a prova escolar a partir dos 16"],
         fontes("abono")),
    guia("dinheiroEsquecido", "recupera", "Dinheiro esquecido em bancos e no Estado",
         "Contas paradas e certificados de familiares.",
         [("Contas", "A Base de Dados de Contas mostra todas as contas em teu nome, grátis."),
          ("Certificados", "Os herdeiros pedem os certificados ao IGCP com a habilitação de herdeiros.")],
         ["Consulta a Base de Dados de Contas", "Pergunta ao IGCP por certificados da família"],
         fontes("bdc", "igcp")),
    guia("voos", "recupera", "Voo atrasado ou cancelado",
         "Quanto podes receber e como reclamar.",
         [("Quanto", "250 € até 1 500 km, 400 € até 3 500 km e 600 € acima, com 3 horas ou mais de atraso."),
          ("Como", "Reclama primeiro à companhia; sem resposta em 2 meses, vai à ANAC.")],
         ["Guarda o cartão de embarque", "Reclama por escrito à companhia"],
         fontes("voos")),
    guia("irsJovemExplicado", "irs", "IRS Jovem explicado",
         "Quanto poupas em cada um dos primeiros 10 anos.",
         [("Quem", "Até aos 35 anos, com salário ou recibos verdes, sem ser dependente."),
          ("Quanto", "100% no 1.º ano, 75% do 2.º ao 4.º, 50% do 5.º ao 7.º e 25% do 8.º ao 10.º.")],
         ["Confirma o ano em que começaste a trabalhar", "Marca o IRS Jovem na declaração"],
         fontes("irs12b")),
    guia("corrigirIRS", "irs", "Enganei-me no IRS: e agora?",
         "Substituição, reclamação ou revisão.",
         [("Substituição", "Entrega uma nova declaração; dentro do prazo, sem coima."),
          ("Reclamação", "Até 120 dias depois da nota de liquidação, ou 2 anos no IRS; a revisão vai até 4 anos.")],
         ["Revê a nota de liquidação", "Entrega a declaração de substituição"],
         fontes("cppt59", "cppt70", "irs140", "lgt78")),
    guia("deducoes", "irs", "As deduções do IRS",
         "Saúde, educação, rendas, despesas gerais e IVA.",
         [("Quanto", "Gerais 35% até 250 €, saúde 15% até 1 000 €, educação 30% até 800 €, rendas 15% até 900 €."),
          ("e-Fatura", "As faturas pendentes têm de ser validadas até ao fim de fevereiro.")],
         ["Pede fatura com NIF", "Valida as pendentes no e-Fatura"],
         fontes("irs78b", "irs78c", "irs78d", "irs78e", "efatura")),
    guia("abrirAtividade", "trabalho", "Abrir atividade e a Segurança Social",
         "O que pagas e quando, nos recibos verdes.",
         [("Primeiro ano", "Só descontas a partir do 12.º mês depois de abrir atividade."),
          ("Depois", "21,4% sobre 70% do que faturas, com declaração trimestral.")],
         ["Abre atividade no Portal das Finanças", "Põe de lado todos os meses", "Entrega a declaração trimestral"],
         fontes("independente")),
    guia("recibosOuEmpresa", "trabalho", "Recibos verdes ou empresa?",
         "Quando compensa abrir uma sociedade.",
         [("Recibos verdes", "No regime simplificado, 75% do que faturas por serviços paga IRS."),
          ("Empresa", "IRC de 15% nos primeiros 50 000 € de lucro, 19% acima; mas há contabilidade e salários.")],
         ["Simula no Lume os dois cenários", "Fala com um contabilista antes de mudar"],
         fontes("irs31", "irc87")),
    guia("arrendar", "casa", "Arrendar: contrato e registo",
         "O contrato tem de estar nas Finanças — é a porta para os apoios.",
         [("Registo", "O senhorio comunica o contrato até ao fim do mês seguinte ao início."),
          ("Porquê", "Sem registo, não há Porta 65 nem dedução das rendas.")],
         ["Pede o comprovativo do registo", "Confirma os recibos no e-Fatura"],
         fontes("contrato", "irs78e")),
    guia("comprarCasa", "casa", "Comprar casa: crédito, FINE e seguros",
         "O que o banco tem de te dar e o que podes escolher.",
         [("FINE", "A ficha com a TAEG e todos os custos; o banco fica preso à proposta 30 dias."),
          ("Seguros", "Podes trazer o seguro de vida de outra seguradora, se tiver a mesma cobertura.")],
         ["Compara a TAEG de pelo menos 3 bancos", "Simula o seguro de vida fora do banco", "Confirma o IMT Jovem"],
         fontes("dl74", "comprarCasa", "cimt")),
    guia("ppr", "poupar", "PPR: quando compensa",
         "A dedução no IRS e o que perdes se resgatares cedo.",
         [("Dedução", "20% das entregas, até 400 € até aos 35 anos."),
          ("Resgate", "Fora dos casos previstos na lei, devolves o benefício.")],
         ["Vê quanto falta para o teto", "Entrega até 31 de dezembro"],
         fontes("ebf21")),
    guia("corretoraEstrangeira", "poupar", "Investir com uma corretora estrangeira",
         "O Anexo J e o que tens de declarar.",
         [("Anexo J", "Dividendos, juros e mais-valias no estrangeiro declaram-se aqui."),
          ("Contas", "As contas no estrangeiro também se indicam, mesmo sem rendimento.")],
         ["Descarrega o relatório anual", "Preenche o Anexo J"],
         fontes("anexoJ")),
    guia("bebe", "momentos", "Vem aí um bebé",
         "Abono pré-natal, licença parental e abono de família.",
         [("Antes", "Abono pré-natal a partir da 13.ª semana de gravidez."),
          ("Depois", "Licença de 120 a 180 dias e abono de família; pede até 6 meses depois do nascimento.")],
         ["Pede o abono pré-natal", "Combina a partilha da licença", "Pede o abono de família"],
         fontes("preNatal", "parental", "abono")),
    guia("semEmprego", "momentos", "Fiquei sem emprego",
         "O que fazer nos primeiros dias.",
         [("Subsídio", "Tens 90 dias para pedir; precisas de 360 dias de descontos em 2 anos."),
          ("Tarifas", "Com o subsídio, tens tarifa social de luz e gás.")],
         ["Pede a declaração ao empregador", "Inscreve-te no IEFP", "Pede o subsídio"],
         fontes("desemprego", "tarifaSocial")),
    guia("fidelizacao", "contratos", "Fidelizações e mudar de operador",
         "Quanto custa sair antes do fim.",
         [("Máximo", "A fidelização não pode passar 24 meses."),
          ("Sair antes", "Pagas no máximo a vantagem que recebeste, proporcional ao tempo que falta.")],
         ["Vê a data de fim na fatura", "Pede ofertas antes do fim"],
         fontes("fidelizacao")),
    guia("devolucoes", "contratos", "Devoluções e garantias",
         "14 dias para devolver online, 3 anos de garantia.",
         [("Online", "Compras à distância podem ser devolvidas em 14 dias sem justificação."),
          ("Garantia", "3 anos para produtos novos.")],
         ["Guarda as faturas", "Usa o livro de reclamações se a loja recusar"],
         fontes("devolucoes", "garantia", "reclamacoes")),
    guia("burlasMBWay", "protecao", "Burlas com MB WAY",
         "O golpe mais comum nas vendas de usados.",
         [("Como funciona", "Pedem-te para ires ao multibanco \"receber\" — e acabas a enviar dinheiro."),
          ("Regra", "Para receber, nunca precisas de ir ao multibanco nem de dar códigos.")],
         ["Nunca partilhes códigos", "Liga ao banco se tiveres dúvidas"],
         fontes("burlas")),
    guia("phishingFinancas", "protecao", "Mensagens falsas das Finanças",
         "SMS e emails que pedem pagamentos ou dados.",
         [("Sinais", "Links estranhos, urgência e pedidos de dados bancários."),
          ("O que fazer", "Entra sempre pelo Portal das Finanças, nunca pelo link.")],
         ["Não cliques no link", "Confirma no Portal das Finanças"],
         fontes("phishing")),
]

# MARK: - Escrita

def main():
    pacote = {
        "pais": "PT", "versao": 2, "revistoEm": REVISTO,
        "parametros": PARAMETROS,
        "perguntas": PERGUNTAS,
        "direitos": DIREITOS,
        "verificacoes": VERIFICACOES,
        "prazos": PRAZOS,
        "guias": GUIAS,
    }
    raiz = os.path.join(os.path.dirname(__file__), "..", "..")
    destino = os.path.join(raiz, "Lume", "Recursos", "PacotePT.json")
    with open(destino, "w", encoding="utf-8") as ficheiro:
        json.dump(pacote, ficheiro, ensure_ascii=False, indent=2)
        ficheiro.write("\n")
    total = len(DIREITOS) + len(VERIFICACOES) + len(PRAZOS) + len(GUIAS)
    print(f"{destino}: {total} regras, {len(PARAMETROS)} parâmetros, {len(PERGUNTAS)} perguntas")


if __name__ == "__main__":
    main()

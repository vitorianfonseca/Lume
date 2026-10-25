# As perguntas do questionário do pacote PT. Importado por gerar_pt.py.

DISTRITOS = ["Aveiro", "Beja", "Braga", "Bragança", "Castelo Branco", "Coimbra", "Évora", "Faro",
             "Guarda", "Leiria", "Lisboa", "Portalegre", "Porto", "Santarém", "Setúbal",
             "Viana do Castelo", "Vila Real", "Viseu", "Açores", "Madeira"]

def _id(nome):
    import unicodedata
    s = unicodedata.normalize("NFKD", nome).encode("ascii", "ignore").decode()
    return "".join(p.capitalize() if i else p.lower() for i, p in enumerate(s.split()))

def opcoes(*pares):
    return [{"id": i, "texto": t} for i, t in pares]

def sim_nao(id, bloco, texto, ajuda=None, **extra):
    p = {"id": id, "bloco": bloco, "texto": texto, "tipo": "simNao"}
    if ajuda: p["ajuda"] = ajuda
    p.update(extra)
    return p

PERGUNTAS = [
    # Tu
    {"id": "dataDeNascimento", "bloco": "Tu", "texto": "Quando nasceste?", "tipo": "data",
     "ajuda": "Muitos apoios dependem da idade (até aos 35, por exemplo)."},
    {"id": "distrito", "bloco": "Tu", "texto": "Em que distrito vives?", "tipo": "escolha",
     "opcoes": opcoes(*[(_id(d), d) for d in DISTRITOS])},
    sim_nao("residenteEmPortugal", "Tu", "Vives em Portugal de forma permanente?",
            "És residente fiscal em Portugal."),

    # Trabalho
    {"id": "situacao", "bloco": "Trabalho", "texto": "Qual é a tua situação hoje?", "tipo": "escolha",
     "opcoes": opcoes(("estudante", "Estudante"), ("contaDeOutrem", "Trabalho por conta de outrem"),
                      ("contaPropria", "Trabalho por conta própria (recibos verdes ou empresa)"),
                      ("desempregado", "Desempregado/a"), ("outro", "Outra situação"))},
    sim_nao("primeiroAnoDeAtividade", "Trabalho", "Abriste atividade há menos de 12 meses?",
            mostrarSe={"igual": ["situacao", "contaPropria"]}),
    {"id": "faturacaoAnualEscalao", "bloco": "Trabalho", "texto": "Quanto faturas por ano, mais ou menos?",
     "tipo": "escolha", "mostrarSe": {"igual": ["situacao", "contaPropria"]},
     "opcoes": opcoes(("ate15000", "Até 15 000 €"), ("15000a50000", "15 000 € a 50 000 €"),
                      ("50000a200000", "50 000 € a 200 000 €"), ("mais200000", "Mais de 200 000 €"))},

    # Casa
    {"id": "habitacao", "bloco": "Casa", "texto": "Onde vives?", "tipo": "escolha",
     "opcoes": opcoes(("pais", "Em casa dos pais ou de família"), ("arrendada", "Numa casa arrendada"),
                      ("propria", "Em casa própria, já paga"), ("creditoHabitacao", "Em casa própria, com crédito"))},
    sim_nao("contratoRegistado", "Casa", "O contrato de arrendamento está registado nas Finanças?",
            "O senhorio comunica-o às Finanças; costuma vir com o recibo de renda eletrónico.",
            mostrarSe={"igual": ["habitacao", "arrendada"]}),
    sim_nao("primeiraHabitacao", "Casa", "Nunca tiveste casa própria?",
            "Conta só a casa onde vives (habitação própria e permanente).",
            mostrarSe={"em": ["habitacao", ["pais", "arrendada"]]}),

    # Agregado
    {"id": "estadoCivil", "bloco": "Agregado", "texto": "Qual é o teu estado civil?", "tipo": "escolha",
     "opcoes": opcoes(("solteiro", "Solteiro/a"), ("casado", "Casado/a"), ("uniaoDeFacto", "Em união de facto"),
                      ("divorciado", "Divorciado/a ou separado/a"), ("viuvo", "Viúvo/a"))},
    sim_nao("temDependentes", "Agregado", "Tens filhos ou outros dependentes a cargo?"),
    {"id": "numeroDeDependentes", "bloco": "Agregado", "texto": "Quantos dependentes?", "tipo": "numero",
     "mostrarSe": {"verdadeiro": "temDependentes"}},
    {"id": "idadeDoDependenteMaisNovo", "bloco": "Agregado", "texto": "Que idade tem o mais novo?", "tipo": "numero",
     "ajuda": "Em anos. Um bebé com menos de um ano conta como 0.", "mostrarSe": {"verdadeiro": "temDependentes"}},

    # Rendimento
    {"id": "rendimentoMensalEscalao", "bloco": "Rendimento",
     "texto": "Quanto ganhas por mês, em bruto?", "tipo": "escolha",
     "ajuda": "O teu rendimento antes de impostos. Se não sabes ao certo, escolhe o mais perto.",
     "opcoes": opcoes(("ate870", "Até 870 €"), ("870a1000", "870 € a 1 000 €"), ("1000a1500", "1 000 € a 1 500 €"),
                      ("1500a2000", "1 500 € a 2 000 €"), ("2000a3000", "2 000 € a 3 000 €"), ("mais3000", "Mais de 3 000 €"))},

    # Especiais
    sim_nao("deficiencia60", "Situações especiais", "Tens incapacidade igual ou superior a 60%?",
            "Com atestado médico de incapacidade multiuso."),
    sim_nao("trabalhadorEstudante", "Situações especiais", "Trabalhas e estudas ao mesmo tempo?"),
    sim_nao("regressouDoEstrangeiro", "Situações especiais", "Voltaste a viver em Portugal depois de anos fora?"),
    sim_nao("investeEmCorretoraEstrangeira", "Situações especiais",
            "Tens dinheiro numa corretora ou banco estrangeiro (ex.: Trading 212, Degiro, Revolut)?"),
    sim_nao("temPPR", "Situações especiais", "Tens um PPR (Plano Poupança Reforma)?"),
]

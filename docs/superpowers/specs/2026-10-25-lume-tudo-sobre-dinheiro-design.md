# Lume: tudo sobre dinheiro

Data: 25/10/2026 · Estado: aprovado pela autora a 25/10/2026 ("aplica agora as coisas, faz as fases todas")

## 1. Intenção

Hoje o Lume regista gastos e diz quanto podes gastar por dia. Quer passar a ser **o sítio onde está tudo o que tem a ver com dinheiro** na vida de uma pessoa:
- o que gasta;
- o que o Estado lhe deve ou lhe pode dar;
- o que está a perder sem saber;
- o IRS;
- trabalhar por conta própria e abrir empresa;
- crédito e parcelas;
- casa;
- os grandes momentos da vida.

**Porquê:** os apoios, as deduções e o dinheiro esquecido existem, mas estão espalhados por dezenas de portais e artigos. Quase ninguém sabe a que tem direito. Os simuladores que já existem não conhecem o dinheiro real da pessoa e não a avisam quando a vida muda:
- o simulador oficial da Segurança Social (43 apoios, cerca de 7 minutos, com os dados pré-preenchidos);
- sites como o tensdireito.com e o as-tuas-ajudas.pt.

**A vantagem do Lume** é juntar três coisas:
1. o dinheiro real da pessoa (movimentos, rendimento, contas fixas);
2. um motor de direitos;
3. avisos no momento certo.

E tudo é calculado no iPhone.

**Público de lançamento:** jovens adultos em Portugal, entre os 18 e os 35 anos, como a autora. Os outros países entram depois, um de cada vez, através de "pacotes de país" (ver a secção 5).

## 2. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
- Em 10 minutos de questionário, a pessoa vê três listas:
  - a que **tem direito**, com o valor estimado e o que fazer;
  - a que **quase** tem direito, e o que lhe falta;
  - o que **vem no futuro** ("aos 25 perdes isto", "até aos 35 tens isto na primeira casa").
- O Lume avisa antes de cada prazo: candidaturas, e-Fatura, IRS, PPR até 31/12, obrigações de quem trabalha por conta própria.
- Cada informação tem **fonte oficial e data de revisão** visíveis.
- A informação fica organizada por temas e fácil de encontrar. Nada fica perdido no Perfil.

**Não-objetivos (nesta versão)**
- O Lume não se liga ao Portal das Finanças, à Segurança Social nem aos bancos. Não guarda credenciais e não submete nada em nome da pessoa: explica, calcula e leva-a ao sítio certo.
- Não emite faturas certificadas. Para faturar, encaminha para o portal ou para software certificado.
- Não há outros países antes de Portugal estar completo.
- A tradução da app para outros idiomas é um projeto à parte (ver a auditoria de 25/10). O código novo deve, no entanto, ser fácil de traduzir.

**Anti-objetivos (falha mesmo que funcione)**
- **Mostrar um valor ou uma regra errada ou desatualizada como se fosse certa.** Uma regra sem fonte oficial confirmada não aparece. Uma regra com a validade expirada aparece marcada como "a rever".
- **Parecer aconselhamento fiscal ou jurídico.** O tom é "isto existe, isto é o que diz a lei, confirma aqui". Nos casos complexos de empresa, o Lume sugere um contabilista certificado.
- **Enviar as respostas do questionário para fora do iPhone.** O cálculo dos direitos é sempre local.
- **Perder o que já é bom.** A rapidez do Registar, o design "ouro no branco" e a regra "a app faz as contas, a IA só interpreta" mantêm-se.

## 3. Organização da app (separadores)

O iOS só mostra bem 5 separadores. A ordem, decidida pela autora a 25/10, põe o Resumo no meio: **Movimentos · Planear · Resumo · Descobrir · (+) Registar**. O (+) dourado passa para a ponta direita, onde o polegar chega melhor (esta posição foi decisão minha). A app continua a abrir no Registar.

O conteúdo de cada separador:

| Antes | Depois | O que tem |
|---|---|---|
| Resumo | **Resumo** | Igual, mais um cartão **"Para ti"**: os 1 a 3 avisos mais importantes de hoje (prazo, dinheiro a recuperar, apoio novo). O avatar no canto abre o **Perfil**. |
| Movimentos | **Movimentos** | Igual. |
| (+) Registar | **(+) Registar** | Igual. |
| Planear | **Planear** | Os teus planos. Segmentos: **Orçamentos · Objetivos · Dívidas** (novo: parcelas, créditos, cartões). |
| Perfil | **Descobrir** (novo) | O mundo à volta do teu dinheiro (secção 4). |

**O Perfil sai da barra** e passa para o avatar no topo do Resumo, um padrão comum (Revolut, App Store). As definições não mudam. Esta é a maior mudança de navegação e foi uma decisão minha (secção 8).

## 4. O separador "Descobrir"

**Topo**
- Um cartão de destaque com a soma das oportunidades: "Encontrámos ~1 240 € para ti", com a nota "estimativa, confirma cada um".
- Enquanto o questionário não está feito, o cartão mostra o progresso: "Responde a mais 6 perguntas".
- Por baixo, os **próximos prazos** (3 linhas).

**Temas (cada um é um ecrã)**
1. **Apoios e direitos.** Mostra o resultado do questionário nas três colunas: Tens direito · Quase · No futuro. Cada apoio tem:
   - o que é;
   - porque tens direito (as respostas que contaram);
   - o valor estimado;
   - como pedir, em passos;
   - os documentos;
   - os prazos;
   - o link oficial, a fonte e a data de revisão.
2. **Recupera.** Verificações de dinheiro esquecido ou perdido, cada uma com estado (por ver · feito · não se aplica) e valor possível:
   - IRS de anos anteriores ainda corrigíveis (declaração de substituição, reclamação graciosa, revisão do ato tributário);
   - IRS Jovem não ativado;
   - dependentes ou PPR esquecidos;
   - faturas por validar no e-Fatura;
   - contas bancárias esquecidas (Base de Dados de Contas do Banco de Portugal; ao fim de 15 anos sem movimentos o saldo passa para o Estado);
   - certificados de aforro de familiares (IGCP);
   - tarifas sociais (luz, gás, água, internet);
   - transferência do seguro de vida do crédito;
   - subscrições esquecidas, a partir dos movimentos;
   - voos atrasados ou cancelados (250 a 600 €, regra europeia);
   - devoluções em 14 dias e garantias (ligação ao que já existe).
3. **IRS.**
   - **Deduções do ano em tempo real**, calculadas a partir dos movimentos e das categorias: saúde, educação, rendas, despesas gerais, IVA por exigência de fatura, PPR. Mostra quanto falta para cada teto.
   - **Simulação** de reembolso ou de pagamento.
   - **Calendário:** e-Fatura até ao fim de fevereiro, entrega entre abril e junho, PPR até 31/12.
   - **Escolhas que poupam:** conjunta ou separada, IRS Jovem, englobamento.
   - **Checklist** para o dia de entregar.
   - Aviso do **Anexo J** para quem investe numa corretora estrangeira.
4. **Trabalho e empresa.**
   - **Salário:** bruto e líquido explicados, subsídio de refeição, Segurança Social.
   - **Recibos verdes:** abrir atividade, 12 meses de isenção de Segurança Social na primeira vez, quanto pôr de lado, declarações trimestrais.
   - **Abrir empresa:** ENI vs. Unipessoal/Lda (custos, responsabilidade, IRS vs. IRC), simulador "recibos verdes ou empresa", passo a passo (início de atividade em 15 dias, RCBE em 30), regime de IVA.
   - **Gerir:** a pessoa marca uma conta e as categorias como "da atividade". O Lume reserva sozinho a parte do IRS, da Segurança Social e do IVA, e mostra o calendário de obrigações e as despesas da atividade com talão.
5. **Casa.**
   - Arrendar: Porta 65 Jovem e Porta 65+, rendas no IRS, caução.
   - Comprar: IMT Jovem, garantia pública, quanto juntar, simulação.
   - Ter casa: IMI e isenções.
   - Crédito à habitação: transferir o crédito ou o seguro, amortizar (comissão máxima de 0,5% na taxa variável e 2% na fixa).
6. **Poupar e investir.** PPR e a sua dedução, Certificados de Aforro e do Tesouro, fundo de emergência calculado pelos gastos reais, primeiro investimento explicado.
7. **Momentos de vida.** Checklists com dinheiro, direitos e prazos para: primeiro emprego, sair de casa, casar ou união de facto, bebé, separação, emigrar ou regressar (Programa Regressar), herança (contas do falecido, certificados, seguros, prazos), desemprego.
8. **Contratos e consumo.** Fidelizações a acabar (a pessoa indica a data), comparação de energia (link para o simulador da ERSE), comissões bancárias e serviços mínimos bancários.
9. **Proteção.** Burlas comuns (MB Way, phishing, falsos sites das Finanças), seguros que tens e os que te faltam.
10. **Explica-me isto.** A pessoa fotografa uma carta, contrato ou fatura. O texto é lido no iPhone (Vision) e explicado pelo modelo do iPhone (Foundation Models), em linguagem simples, com "o que tens de fazer" e "até quando". Nada é enviado, a menos que a pessoa use a chave do Claude (opção que já existe).

**Planear → Dívidas (novo segmento)**
- Parcelas e créditos com o custo real (TAEG, total pago vs. preço).
- Mapa de compromissos futuros: quanto do rendimento de cada mês já está prometido.
- Alerta de acumulação de pagamentos fracionados.
- Plano para sair das dívidas (bola de neve ou avalanche) com data de "livre".

## 5. Motor de regras e pacotes de país

**Formato: um pacote por país**
- Um ficheiro JSON, `Pacotes/PT.json`, no mesmo espírito do `RegrasDeGarantia.json` que já existe. Tem a versão, a data de revisão e o país, e contém:
  - **perguntas**: id, texto, tipo, opções e condição para aparecer;
  - **apoios e direitos**: id, tema, condições de elegibilidade, condições "quase" com o passo que falta, condições "futuro", estimativa de valor, passos, documentos, prazos, link oficial, fonte, data de revisão e validade;
  - **verificações do Recupera**;
  - **prazos do calendário fiscal**;
  - **parâmetros**: IAS, tetos de dedução, escalões.
- As condições são uma pequena linguagem declarativa (comparações e e/ou sobre as respostas e os dados do Lume). Não há código vindo de fora.
- O motor é **Swift puro, testado**, igual para todos os países. Recebe o perfil e o pacote e devolve os resultados.

**Atualizações**
- O pacote vem dentro da app e pode ser substituído por uma versão mais recente, publicada como ficheiro estático assinado. Assim a lei de cada ano, que muda com o Orçamento do Estado em outubro, chega sem nova versão na App Store.
- Se a assinatura falhar, usa-se o pacote da app.
- Ver a dúvida B na secção 9 (onde alojar o ficheiro).

**Regras de qualidade**
- Cada regra visível tem fonte oficial (portal do Estado ou Diário da República) e data de revisão.
- Uma regra marcada "por confirmar" nunca aparece à pessoa.
- Uma regra com a validade expirada aparece com o aviso "a rever".

**O perfil da pessoa**
- As respostas do questionário ficam num modelo SwiftData (sincroniza pelo iCloud dela).
- Pode ser revisto por partes, e algumas respostas são deduzidas (por exemplo a idade, a partir da data de nascimento).
- Quando a pessoa faz anos, muda de situação ou o pacote é atualizado, os resultados voltam a ser calculados e as novidades aparecem no "Para ti".

## 6. Questionário

- **Adaptativo:** cada resposta esconde os ramos que deixam de se aplicar. O alvo é cerca de 10 minutos para o caso típico.
- **Por blocos que se retomam:**
  - tu (data de nascimento, região, nacionalidade/residência);
  - trabalho (estudante, por conta de outrem, independente, desempregado);
  - casa (com os pais, arrendada, própria, com crédito);
  - agregado (estado civil, dependentes);
  - rendimento aproximado (por escalões, nunca exato se não for preciso);
  - situações especiais (deficiência, trabalhador-estudante, emigrou ou regressou, pessoa idosa a cargo).
- Se a pessoa não sabe uma resposta, há sempre "não sei / prefiro não dizer". Nesse caso o resultado diz "talvez tenhas direito" em vez de esconder.

## 7. Fases (ordem de construção)

0. **Arrumar a casa.** Corrigir os testes da cópia de segurança `.lume`, que rebentam porque o contentor é libertado, e acabar esse trabalho, que está por fazer commit.
1. **Esqueleto da nova organização.** O separador Descobrir, o Perfil no avatar, o cartão "Para ti" e o segmento Dívidas vazio. Os ecrãs dos 10 temas com conteúdo estático com fonte, primeiro nos temas mais usados (IRS, Recupera, Casa, Trabalho e empresa).
2. **Motor + pacote PT + questionário + Apoios e direitos.** Inclui a pesquisa e a verificação das regras nas fontes oficiais, que é um trabalho grande por si.
3. **Recupera e calendário com notificações.**
4. **IRS a partir dos movimentos.** Inclui ligar as categorias às deduções e a simulação.
5. **Trabalho e empresa:** simuladores e "Gerir".
6. **Dívidas e Casa** (simuladores).
7. **Momentos de vida, Explica-me isto e Proteção.**

Cada fase termina com testes e capturas no simulador, e só então passa à seguinte.

## 8. Decisões tomadas por mim (para rever)

- O **Perfil sai da barra** e passa para o avatar no Resumo, para dar lugar ao **Descobrir**.
- O nome do separador é "**Descobrir**". Alternativas: "Para ti", "Direitos", "Mais".
- As **Dívidas** ficam no Planear, porque são planos teus, e não no Descobrir.
- Os ecrãs novos seguem o design atual do Lume (Tema, Componentes, "ouro no branco"). Não há Figma para eles.
- O pacote de regras é um ficheiro de dados com motor genérico, não código por apoio.
- As **estimativas de valor** são sempre intervalos ou "até X €", nunca valores exatos.

## 9. Dúvidas em aberto

- A. Valores e regras: cada número deste documento vem de pesquisa em fontes não oficiais (blogues e imprensa). Na fase 2 é preciso confirmar tudo nas fontes oficiais antes de mostrar.
- B. Atualizações do pacote sem nova versão: precisam de um sítio para alojar o ficheiro (por exemplo GitHub Pages ou CloudKit público). Até isso estar decidido, o pacote vai dentro da app.
- C. O Premium continua por decidir (ver a auditoria de 25/10). Este desenho funciona todo sem ele.

# Lumi — a assistente da Lume

## Intenção

Ter na Lume uma assistente de conversa, chamada **Lumi**, ao estilo da da Revolut: perguntas
em linguagem normal sobre o dinheiro e respostas que **fazem coisas** — não só texto, mas
cartões com números, veredictos e botões para agir. As perguntas que motivaram a Lumi, nas
palavras da dona do projeto:

- "Onde gasto mais?"
- "Onde posso poupar?"
- "Que subscrição não vale a pena ter?"
- "Podes cancelar a subscrição por mim?"
- "Podes organizar o dinheiro?" — em especial: "ganhei 10 € a meio do mês; a distribuição
  inicial já estava feita, quero que faça a distribuição do dinheiro que entrou".

E, ligado a isto: **o questionário da divisão tem de ser mais completo e adaptar-se a cada
mês**, conforme as necessidades desse mês.

## Objetivos

1. Um ecrã de chat da Lumi, aberto a partir do Resumo, de `lume://lumi` e da Siri.
2. Respostas com cartões para as cinco perguntas acima, com dados reais da Lume.
3. Repartir dinheiro que entra a meio do mês por cima da divisão já feita.
4. Questionário da divisão em duas partes: perfil (raro) + "este mês" (adaptativo).
5. Funciona sempre: com o Claude (se houver chave), com o Apple Intelligence, ou só com regras.

## Não-objetivos

- Não mexe em dinheiro real nem fala com bancos ou com os serviços (Netflix, Spotify…).
- Não apaga movimentos nem categorias.
- Não é um chat genérico ("escreve-me um poema"): fora das finanças da pessoa, responde
  com delicadeza que só sabe ajudar com o dinheiro dela.
- Sem conversas na nuvem: o histórico fica no iPhone.

## Anti-objetivos (seria falhar, mesmo a funcionar)

- **Números inventados.** Nenhum valor no ecrã pode vir do modelo. Segue a regra da casa
  (`InterpretadorClaude`, `AjusteDaDivisao`): o modelo escolhe/propõe, o Swift calcula e valida.
- **Agir sem confirmação.** Qualquer alteração passa por um cartão com "Confirmar"/"Aplicar".
- **Prometer o que não faz.** "Cancela por mim" nunca pode dar a entender que o serviço foi
  cancelado; diz claramente o que a Lume fez e o que falta a pessoa fazer.
- Tom de sermão ou julgamento sobre os gastos.

## Como funciona (decidido)

### Arquitetura: intenção → ferramenta determinística → cartão

1. A frase da pessoa (ou o toque numa sugestão) é traduzida numa **intenção** com
   parâmetros: `gastos(periodo)`, `poupar`, `subscricoes`, `cancelar(nome)`,
   `repartir(valor?)`, `organizarMes`, `perguntaLivre`, `foraDoAmbito`.
   - Claude (structured outputs) → Foundation Models (`@Generable`) → regras por
     palavras-chave em PT e EN (como o `InterpretadorPorRegras`). Mesmo padrão de recurso
     que o `DivisaoComRecurso`.
2. Cada intenção tem uma **ferramenta em Swift** que lê o SwiftData e calcula tudo
   (testável sem modelo).
3. A resposta é **uma frase curta + um ou mais cartões + 2–3 sugestões** de seguimento. A
   frase pode ser escrita pelo modelo a partir dos factos calculados, mas os números dos
   cartões vêm sempre do Swift; sem modelo, a frase vem de modelos de texto localizados.
4. `perguntaLivre` (ex.: "quanto gastei no Pingo Doce em setembro?"): o modelo recebe um
   resumo de factos calculados (totais por categoria/loja/mês dos últimos 6 meses) e
   responde só com base neles; se não estiver lá, diz que não sabe. Só com IA; sem IA,
   responde com as sugestões disponíveis.

### As cinco respostas

- **Onde gasto mais** — top categorias e lojas do mês (ou período pedido), barras, variação
  face ao mês anterior. Cartão "Gastos".
- **Onde posso poupar** — sinais calculados: categorias acima do limite ou do ritmo do mês,
  categorias que subiram face à média de 3 meses, pequenas compras frequentes que somadas
  pesam (ex.: café), subscrições candidatas, e ligação às ideias do Descobrir. Cada sinal
  com o valor por mês/ano. Cartões "Sugestão".
- **Subscrições que não valem a pena** — a partir de `Recorrente` (`eSubscricao`, subidas
  de preço via `AnaliseDeRecorrentes`, fim de fidelização, resposta a "ainda usas?",
  sobreposições do mesmo tipo, ex.: dois serviços de streaming). Veredicto por subscrição
  ("Rever" / "Ok"), custo anual, motivo. Cartão "Subscrição" com "Cancelar" e "Manter".
- **Cancelar por mim** — a Lumi não cancela o serviço. Faz:
  - assinaturas da App Store → abre a folha da Apple (`manageSubscriptionsSheet`);
  - serviços conhecidos → abre a página de cancelamento (lista curta de URLs na app);
  - restantes → texto do pedido de cancelamento pronto a copiar/enviar;
  - depois de a pessoa confirmar, marca a `Recorrente` como inativa na Lume e diz quanto
    passa a poupar por ano. "Manter" regista que ainda usa (`ultimaPerguntaDeUso`).
- **Organizar o dinheiro** — dois casos:
  - **início do mês / "organiza o meu mês"** → abre o questionário da divisão (abaixo);
  - **dinheiro extra a meio do mês** (receita registada, ou "recebi 10 €") → proposta de
    repartição **por cima** dos limites atuais: (1) tapar categorias acima do limite ou
    quase, (2) metas com prazo atrasadas, (3) o resto na proporção da divisão do início do
    mês. Cartão "Repartir" com "Aplicar" e "Ajustar". Aplicar soma aos `orcamentoMensal`
    das categorias e ao `valorPoupado`/poupança planeada. Ao registar uma receita a meio do
    mês, aparece um convite para a Lumi repartir.

### Questionário da divisão, mais completo e adaptativo (ecrã com passos)

Continua a ser o ecrã de passos atual (`QuestionarioDeDivisaoView`), com duas partes:

1. **O teu perfil** — o que já existe (agregado, habitação, dívidas, estilo, rendimento)
   mais transporte (carro/passe/nenhum), animais, seguros, fundo de emergência (meses).
   Respondido uma vez; depois só "Mudou alguma coisa?" com tudo preenchido.
2. **Este mês** — perguntas escolhidas por **regras** (sem IA) a partir dos dados e da
   época:
   - o mês anterior: categorias que passaram do limite ("aumentar ou apertar?") e as que
     sobraram ("baixar?");
   - pagamentos que só caem neste mês: recorrentes anuais, fim de fidelização;
   - época: setembro (regresso às aulas), dezembro (Natal), junho–agosto (férias),
     abril–junho (IRS);
   - metas com prazo atrasadas ("faltam X €/mês, aumentamos?");
   - rendimento: variável → "quanto recebeste?"; fixo mas diferente do habitual → "foi um
     extra?";
   - sempre: "Há alguma coisa diferente este mês?" (texto livre).
   As respostas entram no pedido ao modelo e nas regras da `DivisaoPorRegras`; o
   `AjusteDaDivisao` continua a garantir as regras.

### O ecrã

- Botão da Lumi no canto superior do Resumo; abre em ecrã inteiro. A barra de separadores
  não muda. Também `lume://lumi` e um App Shortcut "Pergunta à Lumi".
- Abre com saudação e 4 sugestões: "Onde gasto mais?", "Onde posso poupar?", "Que
  subscrições não valem a pena?", "Organiza o meu mês".
- Campo de texto + microfone (a voz que a app já tem).
- Cartões: Gastos, Sugestão, Subscrição, Repartir, Confirmar.
- Histórico guardado só no iPhone; botão para apagar a conversa.
- Visual da Lume (tipografia, cartões, castanho/café); nada de verde no modo escuro.
- Português e inglês, como o resto da app.

### Plus

- Grátis: Lumi com "Onde gasto mais?" e perguntas simples sobre gastos.
- Plus: subscrições (análise e cancelar), onde poupar, repartir o dinheiro e o questionário
  adaptativo do mês. Nova `LumePlus.Funcionalidade` para a Lumi.

## Fica ao critério de quem constrói

- Nomes dos tipos e ficheiros (seguir o português da casa).
- A forma exata dos cartões e animações, dentro do estilo da app.
- Os limiares dos sinais de poupança (ex.: "subiu" = +20 % face à média de 3 meses).
- A lista de serviços com página de cancelamento conhecida.
- Quantas mensagens o histórico guarda.

## Decisões tomadas depois da revisão (escolhas de quem desenhou)

- **O dinheiro extra só vale para este mês.** `Categoria.orcamentoMensal` continua a ser o
  limite base, que a divisão do início do mês define. Os reforços passam a ser guardados num
  modelo novo, `ReforcoDoLimite` (ano, mês, categoria, valor). Tem todos os campos opcionais
  ou com valor por omissão, por causa do CloudKit, e entra na cópia de segurança.
  - O limite efetivo de um mês é o limite base mais os reforços desse mês, calculados por um
    só auxiliar (`Categoria.limite(ano:mes:reforcos:)`).
  - Quem hoje lê `orcamentoMensal` para mostrar o mês passa a usar esse auxiliar: Orçamento,
    Resumo, Fecho do mês, widget e aviso de compra.
- **"A proporção da divisão do início do mês"** são os limites base, ou seja, os
  `orcamentoMensal`. Como os reforços ficam à parte, estes valores não mudam quando entra
  dinheiro extra.
- **O que "Aplicar" faz:**
  - Nas categorias, cria um `ReforcoDoLimite` por cada uma.
  - Nas metas, soma o valor a `Meta.valorPoupado` e cria um `ReforcoDaMeta`, como faz o
    Orçamento.
  - A parte de folga não vai para lado nenhum: fica disponível para gastar. Só o que vai
    para metas se soma a `DefinicoesDoMes.poupancaPlaneada`.
  - Soma o valor a `DefinicoesDoMes.rendimentoEsperado` do mês, para o plano bater certo com
    o que entrou — mas só se o mês já tiver um rendimento maior que 0.
  - Só se aplica no mês para que a proposta foi feita e se todas as categorias e metas ainda
    existem; senão o cartão fica "fora de prazo" e a Lumi pede para refazer.
  - Uma nova divisão do mês (Dividir rendimento) apaga os reforços desse mês, porque já conta
    com o dinheiro que entrou.
  - Não cria nenhuma transação: a receita já foi registada, ou a pessoa disse apenas que
    recebeu o dinheiro.
- **O perfil alargado** fica em `RespostasDaDivisao` (UserDefaults), com campos novos com
  valor por omissão. Assim as respostas antigas continuam a ser lidas sem erro. Não junta com
  o `PerfilFinanceiro` do Descobrir nesta versão.
- **O histórico do chat** fica num ficheiro JSON local em Application Support. Não usa o
  SwiftData, não vai para o iCloud nem para a cópia de segurança e guarda as últimas 200
  mensagens.
- **Assinaturas da App Store:** o cartão "Cancelar" mostra sempre o botão "Assinaturas da
  Apple" como opção secundária. Quando o serviço é conhecido, mostra também a página de
  cancelamento desse serviço. Nos outros casos mostra o texto do pedido de cancelamento.
- **Plano grátis:** inclui "Onde gasto mais?" e a pergunta livre sobre gastos, quando há IA
  disponível.

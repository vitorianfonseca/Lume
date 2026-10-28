<div align="center">

<img src="docs/icon.png" alt="Ícone da Lume" width="120" />

# Lume

**Diz o que gastaste. O resto é connosco.**

Finanças pessoais para iOS — regista uma despesa numa frase, por voz ou com uma fotografia do talão, e a app diz-te quanto podes gastar hoje.

[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://swift.org)
[![iOS 27](https://img.shields.io/badge/iOS-27-000000?logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue)](https://developer.apple.com/xcode/swiftui/)
[![SwiftData](https://img.shields.io/badge/Dados-SwiftData%20%2B%20CloudKit-6E56CF)](https://developer.apple.com/xcode/swiftdata/)
[![Tests](https://img.shields.io/badge/Testes-234%20passing-30A46C?logo=testinglibrary&logoColor=white)](#testes)
[![Privacidade](https://img.shields.io/badge/Servidores-nenhum-8A6A4C)](#arquitetura)

</div>

<br>

<p align="center">
  <img src="docs/screenshots/hoje.png" width="200" alt="Ecrã Hoje — resumo do mês" />
  <img src="docs/screenshots/registar-confirmacao.png" width="200" alt="Registar uma despesa por texto" />
  <img src="docs/screenshots/movimentos.png" width="200" alt="Lista de movimentos" />
  <img src="docs/screenshots/perfil.png" width="200" alt="Perfil" />
</p>

---

> **A app faz as contas, a IA só interpreta.** Nenhum modelo de linguagem calcula totais, saldos ou o número diário — isso é sempre Swift determinístico e testado. A IA só transforma texto livre em dados estruturados, e nada é gravado sem confirmação.

Feita com Swift 6, SwiftUI, SwiftData e Foundation Models. **Sem servidores, sem analytics, sem dependências externas** — os dados ficam no iPhone e sincronizam só através do iCloud da própria pessoa.

## Índice

- [Registar uma despesa](#registar-uma-despesa)
- [Perceber o mês](#perceber-o-mês)
- [Planear](#planear)
- [Lumi, a assistente](#lumi-a-assistente)
- [Descobrir](#descobrir)
- [Garantias e talões](#garantias-e-talões)
- [Privacidade e bloqueio](#privacidade-e-bloqueio)
- [Em todo o lado](#em-todo-o-lado)
- [Arquitetura](#arquitetura)
- [Testes](#testes)
- [Correr o projeto](#correr-o-projeto)

---

## Registar uma despesa

Três formas de dizer o que gastaste, todas a terminar no mesmo cartão de confirmação — nada é gravado sem se rever primeiro.

<p align="center">
  <img src="docs/screenshots/registar.png" width="220" alt="Ecrã Registar, vazio" />
  <img src="docs/screenshots/registar-confirmacao.png" width="220" alt="Confirmação depois de escrever uma frase" />
  <img src="docs/screenshots/registar-sugestao-garantia.png" width="220" alt="Sugestão automática de garantia" />
</p>

- **Texto** — "jantar fora 24,50", "uber 8€ ontem", "café 80 cêntimos". Valor, loja, categoria e data saem de uma frase só.
- **Voz** — reconhecimento de fala em pt-PT, no dispositivo sempre que possível.
- **Talão** — a câmara ou a galeria leem a loja, o total e a data com o Vision.
- **Apple Pay automático** — uma automação dos Atalhos regista o pagamento sozinha, sem abrir a app.
- **Siri e Atalhos** — "Ei Siri, regista uma despesa" ou o Botão de Ação.
- Numa compra grande, a Lume sugere logo guardar a garantia.

## Perceber o mês

<p align="center">
  <img src="docs/screenshots/hoje.png" width="220" alt="Resumo do dia e do mês" />
  <img src="docs/screenshots/movimentos.png" width="220" alt="Movimentos agrupados por dia" />
  <img src="docs/screenshots/movimentos-detalhe.png" width="220" alt="Detalhe de um movimento" />
</p>

- **Resumo** — quanto podes gastar hoje, quanto já gastaste e quanto falta até ao fim do mês.
- **Ritmo do mês** — o gasto acumulado contra uma referência linear, num gráfico simples.
- **Movimentos** — lista agrupada por dia, com pesquisa, filtros, edição e apagar por gesto.
- **Fecho do mês** — um resumo em formato de histórias, no estilo "wrapped", com o total, a categoria principal, o dia mais caro e a comparação com o mês anterior.

<p align="center">
  <img src="docs/screenshots/planear-meses-anteriores.png" width="220" alt="Meses anteriores" />
  <img src="docs/screenshots/fecho-do-mes.png" width="220" alt="Fecho do mês, em formato de história" />
  <img src="docs/screenshots/movimentos-pesquisa.png" width="220" alt="Pesquisa nos movimentos" />
</p>

## Planear

<p align="center">
  <img src="docs/screenshots/planear-orcamentos.png" width="220" alt="Orçamentos por categoria" />
  <img src="docs/screenshots/planear-detalhe-categoria.png" width="220" alt="Detalhe de uma categoria" />
  <img src="docs/screenshots/planear-objetivos.png" width="220" alt="Objetivos de poupança" />
</p>

- **Orçamentos por categoria** — barras finas, douradas a partir de 90% do limite; toca numa categoria para ver os movimentos que a compõem.
- **Dividir rendimento** — ao receber dinheiro, divide-o pelas categorias e pela poupança num só gesto. O questionário "à minha medida" tem duas partes: o teu perfil (respondido uma vez) e "Este mês", com perguntas que mudam com o mês passado, as fidelizações a acabar, as metas e a época (aulas, férias, IRS, Natal).
- **Objetivos** — metas de poupança com progresso, prazo e reforços.
- **Contas fixas e subscrições** — descontadas ao mês inteiro, nunca contadas duas vezes, com deteção de subidas de preço e sugestões de novas recorrentes.
- **Dívidas** — cartões, créditos e pagamentos fracionados num só sítio, com o plano para sair (bola de neve ou avalanche) e a data em que ficas livre.
- **Segunda opinião** — antes de comprar, a Lume procura o preço e diz quantos dias do teu ritmo essa compra consome.

<p align="center">
  <img src="docs/screenshots/planear-dividir-rendimento.png" width="220" alt="Dividir o rendimento recebido" />
  <img src="docs/screenshots/perfil-detalhe-recorrente.png" width="220" alt="Detalhe de uma conta fixa" />
  <img src="docs/screenshots/planear-segunda-opiniao.png" width="220" alt="Segunda opinião antes de comprar" />
  <img src="docs/screenshots/planear-dividas.png" width="220" alt="Dívidas e plano para sair" />
</p>

## Lumi, a assistente

<p align="center">
  <img src="docs/screenshots/lumi-inicio.png" width="200" alt="A Lumi ao abrir" />
  <img src="docs/screenshots/lumi-gastos.png" width="200" alt="Onde gasto mais" />
  <img src="docs/screenshots/lumi-repartir.png" width="200" alt="Repartir dinheiro extra" />
  <img src="docs/screenshots/lumi-cancelar.png" width="200" alt="Cancelar uma subscrição" />
</p>

Pergunta-se em linguagem normal (escrito ou falado) e a Lumi responde com cartões que fazem coisas:

- **Onde gasto mais?** — categorias e lojas do mês, com a diferença para o mês anterior.
- **Onde posso poupar?** — limites ultrapassados, categorias a subir face à média, compras pequenas que somam, subscrições a rever — cada uma com o valor por ano.
- **Que subscrições não valem a pena?** — subidas de preço, fidelizações a acabar, uso por confirmar e serviços repetidos; "Cancelar" ou "Manter".
- **Cancela por mim** — a Lume não tem acesso às contas dos serviços, por isso abre a página de cancelamento, as assinaturas da Apple ou dá o pedido já escrito; depois de "Já cancelei", deixa de contar no mês.
- **Recebi 10 €** — reparte dinheiro extra por cima da divisão do mês: primeiro tapa o que passou do limite, depois o que está quase, as metas com prazo e o resto pelo plano. Os reforços valem só para esse mês. Ao registar uma receita com o mês já dividido, a Lumi propõe a repartição.

Os números vêm sempre de Swift; o Claude ou o Apple Intelligence só percebem o pedido (com regras em português e inglês como rede de segurança) e respondem a perguntas livres a partir de factos calculados. Nada muda sem "Aplicar" ou "Já cancelei", e a conversa fica só no iPhone. Abre pelo símbolo no Resumo, por `lume://lumi` ou pela Siri ("Pergunta à Lumi"). "Onde gasto mais?" é grátis; o resto é Lume Plus.

## Descobrir

<p align="center">
  <img src="docs/screenshots/descobrir.png" width="220" alt="Descobrir — o mundo à volta do teu dinheiro" />
  <img src="docs/screenshots/descobrir-apoios.png" width="220" alt="Apoios e direitos" />
  <img src="docs/screenshots/descobrir-direito.png" width="220" alt="Detalhe de um direito, com fontes oficiais" />
</p>

O quinto separador responde a "o que me escapa?". Um questionário curto (idade, trabalho, casa, agregado, rendimento) alimenta um motor de regras que diz a que tens direito — e porquê.

- **Apoios e direitos** — "Tens direito", "Quase" (falta um passo, como registar o contrato), "Talvez" (falta uma resposta) e "Futuro". Cada direito mostra porque aparece, quanto pode valer, como pedir e as fontes oficiais.
- **Recupera** — verificações de dinheiro esquecido: contas paradas, certificados de familiares, faturas pendentes no e-Fatura, voos atrasados, comissões, fidelizações e subscrições que já não usas.
- **IRS do ano** — as deduções que já tens a partir das tuas categorias, quanto falta para cada teto, os prazos e as escolhas que poupam.
- **Trabalho e empresa** — recibos verdes ou sociedade, com IRS, IRC e Segurança Social lado a lado.
- **Casa** — prestação do crédito e IMT Jovem; guias para arrendar e comprar.
- **Explica-me isto** — fotografa uma carta das Finanças ou um contrato e a Lume explica o que diz e o que tens de fazer (no dispositivo, ou com o Claude se escolheres).
- **Para ti** — no Resumo, os prazos e as novidades que importam esta semana.

<p align="center">
  <img src="docs/screenshots/descobrir-recupera.png" width="220" alt="Recupera" />
  <img src="docs/screenshots/descobrir-irs.png" width="220" alt="IRS do ano" />
  <img src="docs/screenshots/descobrir-trabalho.png" width="220" alt="Recibos verdes ou empresa" />
</p>

<p align="center">
  <img src="docs/screenshots/descobrir-questionario.png" width="220" alt="Questionário, uma pergunta de cada vez" />
  <img src="docs/screenshots/descobrir-casa.png" width="220" alt="Casa: prestação e IMT Jovem" />
  <img src="docs/screenshots/descobrir-explica.png" width="220" alt="Explica-me isto" />
</p>

As regras de Portugal vivem em `PacotePT.json` — 64 direitos, verificações, prazos e guias, cada um com fonte oficial (Portal das Finanças, Segurança Social, Diário da República, Portal da Habitação, Banco de Portugal…) e data de validade. O que passa da validade aparece marcado "a rever"; o que não tem fonte oficial não entra. O registo do que foi verificado está em [`docs/pacotes/PT-fontes.md`](docs/pacotes/PT-fontes.md). É informação, não aconselhamento.

## Garantias e talões

Compras acima de um certo valor, nas categorias certas, pedem logo para guardar a garantia — com a foto do talão e um lembrete antes do prazo acabar.

<p align="center">
  <img src="docs/screenshots/perfil-garantias.png" width="220" alt="Lista de garantias" />
  <img src="docs/screenshots/perfil-detalhe-garantia.png" width="220" alt="Detalhe de uma garantia" />
  <img src="docs/screenshots/perfil-nova-garantia.png" width="220" alt="Adicionar uma garantia à mão" />
</p>

- Sugestão automática ao registar uma despesa grande, já preenchida com o produto, a loja e o valor.
- Lista ordenada pelas que acabam primeiro, com um aviso quando faltam 30 dias.
- Lembretes do fim da garantia e do prazo de devolução da loja.
- O valor mínimo que ativa a sugestão é configurável.

## Privacidade e bloqueio

<p align="center">
  <img src="docs/screenshots/perfil-privacidade.png" width="220" alt="Definições de privacidade" />
  <img src="docs/screenshots/perfil-dados.png" width="220" alt="Os teus dados" />
  <img src="docs/screenshots/perfil-registo-automatico.png" width="220" alt="Registo automático por Apple Pay" />
</p>

- **Face ID ou código de 4 dígitos** — a abrir a app, com um atraso configurável depois de ir para segundo plano.
- **Esconder valores** — no widget e no ecrã bloqueado.
- **Tudo local e no iCloud da pessoa** — a Lume não tem servidores nem faz analytics.

## Em todo o lado

<p align="center">
  <img src="docs/screenshots/perfil-contas.png" width="220" alt="Contas e carteiras" />
  <img src="docs/screenshots/perfil-tema.png" width="220" alt="Temas de cor" />
  <img src="docs/screenshots/perfil-botao-acao.png" width="220" alt="Botão de Ação" />
</p>

- **Widget** em três tamanhos e no ecrã bloqueado, com controlos de registo rápido.
- **Contas e carteiras** como cartões, com saldo calculado a partir dos movimentos e cor sugerida pelo banco.
- **Temas** — automático, claro ou escuro, com "ouro no branco" como assinatura visual.
- **Acessibilidade** — Dynamic Type, VoiceOver com frases completas, e respeito por "Reduzir movimento".
- **Inteligência artificial opcional** — Foundation Models no dispositivo por omissão; o Claude da Anthropic como alternativa Premium, com a chave guardada no Keychain.

---

## Arquitetura

```
Lume/
├── Modelos/        @Model SwiftData, compatíveis com CloudKit
├── Dominio/        lógica pura e nonisolated: calculadora do dia, garantias, fecho do mês, direitos, simuladores
├── Interpretacao/  texto, voz e talão para dados estruturados, atrás de um protocolo
├── Dados/          contentor, dados de exemplo, Keychain, notificações, partilha com o widget
├── Interface/      SwiftUI, um separador por pasta, com o tema e os componentes partilhados
└── Intents/        App Intents para a Siri, os Atalhos e o registo automático por Apple Pay
LumeWidget/         WidgetKit
LumeTests/          Swift Testing
```

- **Domínio puro.** A `CalculadoraDoDia`, a `Garantias` e o `FechoDoMes` recebem valores e devolvem valores, sem SwiftUI nem SwiftData — é por isso que se testam facilmente.
- **Interpretação atrás de um protocolo.** O `InterpretadorDeDespesas` tem implementações com Foundation Models, com regras e com o Claude. A fábrica escolhe conforme a disponibilidade, e se uma falhar entra a seguinte.
- **Regras externas em JSON, não em código.** Coisas como a duração legal de uma garantia vivem em `RegrasDeGarantia.json`, com um valor de reserva se o ficheiro faltar — para nunca bloquear a app, e para serem fáceis de rever quando a lei mudar.
- **A lei é dados.** Os direitos de cada país chegam num pacote JSON com condições declarativas (`{"menorQue":["idade","36"]}`), nunca código. Uma resposta em falta dá "talvez", nunca um sim ou não inventado.
- **Nada de estado derivado guardado.** Saldos e totais são sempre calculados a partir dos movimentos.
- **Dinheiro em `Decimal`**, criado sempre a partir de texto e formatado pela região do iPhone, na moeda escolhida no Perfil (em pt-PT: `1 092,90 €`). A Lume não converte valores; o Descobrir fala sempre em euros.
- **Duas línguas.** Português de Portugal é a língua de origem e há tradução completa para inglês (`Localizable.xcstrings`, `InfoPlist.xcstrings` e o catálogo do widget). O interpretador por regras percebe frases nas duas, e os modelos respondem na língua da app. O conteúdo do pacote de regras do Descobrir é português, como a lei a que se refere.
- **Lume Plus com StoreKit 2.** O essencial é grátis; o Plus (mensal ou anual, com uma semana grátis) abre a Lumi completa, o "Explica-me isto", os simuladores de trabalho e casa, o plano de dívidas e os temas extra. Para testar compras no Xcode, o esquema partilhado já aponta para `Lume.storekit`.

## Testes

234 testes com Swift Testing, num calendário fixo em `Europe/Lisbon` e com a app em pt-PT. Cobrem o início e o fim do mês, meses de 28, 30 e 31 dias, dias sem gastos, gastos acima do limite, recorrentes que não podem contar duas vezes, garantias perto do fim e já expiradas, a interpretação de frases, a leitura de talões e o mapeamento das respostas dos modelos, o motor de direitos (lógica de três valores), os simuladores de IRS, IRC e crédito, o plano de dívidas, a moeda e a formatação por região, o que é do Lume Plus, a Lumi (perceber o pedido, análise, repartição ao cêntimo, cancelamento e o que muda ao aplicar), as perguntas do mês, o esquema pronto para o iCloud e a coerência do pacote PT — toda a regra confirmada tem fonte oficial.

```
⌘U no Xcode
```

## Correr o projeto

Abre `Lume.xcodeproj` no Xcode 27 e corre no simulador do iPhone 18 Pro. Em DEBUG, uma base vazia é preenchida com dados de exemplo portugueses. No simulador não há Apple Intelligence nem Face ID por omissão, por isso a interpretação usa a alternativa por regras e o bloqueio pode ser testado com o menu **Features → Face ID** do simulador.

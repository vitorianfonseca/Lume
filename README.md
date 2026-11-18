<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/capa-escuro.jpg">
  <img src="docs/capa-claro.jpg" alt="Lume — Diz o que gastaste. A Lume faz o resto." width="100%">
</picture>

<div align="center">

[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](https://swift.org)
[![iOS 27](https://img.shields.io/badge/iOS-27-000000?logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-1C7CF4)](https://developer.apple.com/xcode/swiftui/)
[![SwiftData](https://img.shields.io/badge/Dados-SwiftData%20%2B%20CloudKit-6E56CF)](https://developer.apple.com/xcode/swiftdata/)
[![Testes](https://img.shields.io/badge/Testes-352%20a%20passar-30A46C)](#testes)
[![Servidores](https://img.shields.io/badge/Servidores-nenhum-8E641F)](#privacidade-e-bloqueio)
[![Línguas](https://img.shields.io/badge/Línguas-pt--PT%20·%20en-C99A3F)](#arquitetura)

**[Funcionalidades](#registar-uma-despesa)** ·
**[Arquitetura](#arquitetura)** ·
**[Testes](#testes)** ·
**[Correr](#correr-o-projeto)** ·
**[Documentação](#documentação)**

</div>

<br>

> [!NOTE]
> **A app faz as contas, a IA só interpreta.** Nenhum modelo de linguagem calcula totais, saldos ou o número diário: isso é sempre Swift determinístico e testado. A IA só transforma texto livre em dados estruturados, e nada é gravado sem confirmação.

Feita com Swift 6, SwiftUI, SwiftData e Foundation Models. **Sem servidores, sem analytics, sem dependências externas.** Os dados ficam no iPhone e sincronizam só através do iCloud da própria pessoa.

<table>
  <tr>
    <td align="center"><b>34 mil</b><br><sub>linhas de Swift</sub></td>
    <td align="center"><b>352</b><br><sub>testes</sub></td>
    <td align="center"><b>64</b><br><sub>regras PT com fonte oficial</sub></td>
    <td align="center"><b>20</b><br><sub>temas, claros e escuros</sub></td>
    <td align="center"><b>2</b><br><sub>línguas completas</sub></td>
    <td align="center"><b>0</b><br><sub>servidores e SDKs</sub></td>
  </tr>
</table>

<p align="center">
  <img src="docs/screenshots/hoje.png" width="19%" alt="Resumo do mês" />
  <img src="docs/screenshots/registar.png" width="19%" alt="Registar uma despesa por texto" />
  <img src="docs/screenshots/descobrir.png" width="19%" alt="Descobrir" />
  <img src="docs/screenshots/lumi-inicio.png" width="19%" alt="A Lumi" />
  <img src="docs/screenshots/escuro/hoje.png" width="19%" alt="Resumo no modo escuro" />
</p>

---

## Registar uma despesa

Três formas de dizer o que gastaste, todas a terminar no mesmo cartão de confirmação. Nada é gravado sem se rever primeiro.

<p align="center">
  <img src="docs/screenshots/registar.png" width="24%" alt="Ecrã Registar" />
  <img src="docs/screenshots/registar-confirmacao.png" width="24%" alt="Confirmação depois de escrever uma frase" />
  <img src="docs/screenshots/registar-sugestao-garantia.png" width="24%" alt="Sugestão automática de garantia" />
  <img src="docs/screenshots/movimentos.png" width="24%" alt="Movimentos" />
</p>

| Forma | Como funciona |
|---|---|
| ✍️ **Texto** | "jantar fora 24,50", "uber 8€ ontem", "café 80 cêntimos". Valor, loja, categoria e data saem de uma frase só. |
| 🎙️ **Voz** | Reconhecimento de fala em pt-PT, no dispositivo sempre que possível. |
| 🧾 **Talão** | A câmara ou a galeria leem a loja, o total e a data com o Vision. |
| 💳 **Apple Pay** | Uma automação dos Atalhos regista o pagamento sozinha, sem abrir a app. |
| 🗣️ **Siri e Atalhos** | "Ei Siri, regista uma despesa", ou o Botão de Ação. |

Numa compra grande, a Lume sugere logo guardar a garantia.

```mermaid
flowchart LR
    F["Frase, voz ou talão"] --> I{"Interpretador"}
    I -->|"1.º"| FM["Foundation Models<br/>no iPhone"]
    I -->|"se escolhido"| C["Claude<br/>(chave da pessoa)"]
    I -->|"sempre disponível"| R["Regras pt-PT + en"]
    FM & C & R --> P["Proposta estruturada"]
    P --> OK["Cartão de confirmação"]
    OK -->|"Confirmar"| SD[("SwiftData")]
    SD --> CK[("iCloud da pessoa")]
    SD --> CD["CalculadoraDoDia<br/>Swift puro, testado"]
    CD --> UI["Resumo · Widget · Lumi"]
```

## Perceber o mês

<p align="center">
  <img src="docs/screenshots/hoje.png" width="24%" alt="Resumo" />
  <img src="docs/screenshots/movimentos-detalhe.png" width="24%" alt="Detalhe de um movimento" />
  <img src="docs/screenshots/fecho-do-mes.png" width="24%" alt="Fecho do mês, em formato de história" />
  <img src="docs/screenshots/planear-meses-anteriores.png" width="24%" alt="Meses anteriores" />
</p>

- **Podes gastar por dia.** Um número só: o que sobra do mês depois das contas fixas e da poupança, a dividir pelos dias que faltam.
- **Ritmo do mês.** O gasto do dia a dia contra o orçamento variável a ritmo constante. As contas fixas ficam de fora, para a renda do dia 1 não pôr o mês "acima do ritmo".
- **Movimentos.** Lista agrupada por dia, com pesquisa, filtros, edição e apagar por gesto.
- **Fecho do mês.** Um resumo em formato de histórias, no estilo "wrapped": o total, a categoria principal, o dia mais caro e a comparação com o mês anterior.

## Planear

<p align="center">
  <img src="docs/screenshots/planear-orcamentos.png" width="24%" alt="Orçamentos por categoria" />
  <img src="docs/screenshots/planear-dividir-rendimento.png" width="24%" alt="Dividir o rendimento" />
  <img src="docs/screenshots/planear-objetivos.png" width="24%" alt="Objetivos de poupança" />
  <img src="docs/screenshots/planear-dividas.png" width="24%" alt="Dívidas e plano para sair" />
</p>

<details>
<summary><b>Tudo o que o Planear faz</b></summary>

<br>

- **Orçamentos por categoria.** Barras finas, douradas a partir de 90% do limite; toca numa categoria para ver os movimentos que a compõem.
- **Dividir rendimento.** Ao receber dinheiro, divide-o pelas categorias e pela poupança num só gesto. O questionário "à minha medida" tem duas partes: o teu perfil (respondido uma vez) e "Este mês", com perguntas que mudam com o mês passado, as fidelizações a acabar, as metas e a época (aulas, férias, IRS, Natal).
- **Objetivos.** Metas de poupança com progresso, prazo e reforços.
- **Contas fixas e subscrições.** Descontadas ao mês inteiro, nunca contadas duas vezes, com deteção de subidas de preço e sugestões de novas recorrentes.
- **Dívidas.** Cartões, créditos e pagamentos fracionados num só sítio, com o plano para sair (bola de neve ou avalanche) e a data em que ficas livre.
- **Segunda opinião.** Antes de comprar, a Lume procura o preço e diz quantos dias do teu ritmo essa compra consome.

</details>

## Lumi, a assistente

<p align="center">
  <img src="docs/screenshots/lumi-inicio.png" width="24%" alt="A Lumi ao abrir" />
  <img src="docs/screenshots/lumi-gastos.png" width="24%" alt="Onde gasto mais" />
  <img src="docs/screenshots/lumi-repartir.png" width="24%" alt="Repartir dinheiro extra" />
  <img src="docs/screenshots/lumi-cancelar.png" width="24%" alt="Cancelar uma subscrição" />
</p>

Uma pérola envolta na fita dourada da Lume. Abre-se em qualquer ecrã puxando para baixo, mais do que o normal. Pergunta-se em linguagem normal (escrito ou falado) e a Lumi responde com cartões que fazem coisas:

| Pergunta | O que acontece |
|---|---|
| **Onde gasto mais?** | Categorias e lojas do mês, com a diferença para o mês anterior. |
| **Onde posso poupar?** | Limites ultrapassados, categorias a subir face à média, compras pequenas que somam, subscrições a rever, cada uma com o valor por ano. |
| **Que subscrições não valem a pena?** | Subidas de preço, fidelizações a acabar, uso por confirmar e serviços repetidos; "Cancelar" ou "Manter". |
| **Cancela por mim** | Abre a página de cancelamento ou as assinaturas da Apple, ou dá o pedido já escrito. Depois de "Já cancelei", deixa de contar no mês. |
| **Recebi 10 €** | Reparte o dinheiro extra: primeiro tapa o que passou do limite, depois o que está quase, as metas com prazo e o resto pelo plano. |

```mermaid
sequenceDiagram
    actor P as Pessoa
    participant L as Lumi
    participant M as MotorDaLumi (Swift)
    participant IA as Modelo (no iPhone ou Claude)
    P->>L: "Onde posso poupar?"
    L->>IA: Que pedido é este?
    IA-->>L: intenção = poupar
    L->>M: analisar(movimentos, limites, recorrentes)
    M-->>L: factos calculados, ao cêntimo
    L-->>P: cartões com valores e ações
    P->>L: "Aplicar"
    L->>M: grava só depois de confirmar
```

Os números vêm sempre de Swift. O Claude ou o Apple Intelligence só percebem o pedido (com regras em português e inglês como rede de segurança) e respondem a perguntas livres a partir de factos calculados. Nada muda sem "Aplicar" ou "Já cancelei", e a conversa fica só no iPhone. Abre pela mascote, por `lume://lumi` ou pela Siri ("Pergunta à Lumi"). "Onde gasto mais?" é grátis; o resto é Lume Plus.

## Descobrir

<p align="center">
  <img src="docs/screenshots/descobrir.png" width="24%" alt="Descobrir" />
  <img src="docs/screenshots/descobrir-apoios.png" width="24%" alt="Apoios e direitos" />
  <img src="docs/screenshots/descobrir-irs.png" width="24%" alt="IRS do ano" />
  <img src="docs/screenshots/descobrir-recupera.png" width="24%" alt="Recupera" />
</p>

O separador que responde a "o que me escapa?". Um questionário curto (idade, trabalho, casa, agregado, rendimento) alimenta um motor de regras que diz a que tens direito, e porquê.

<details>
<summary><b>As seis áreas do Descobrir</b></summary>

<br>

- **Apoios e direitos.** "Tens direito", "Quase" (falta um passo, como registar o contrato), "Talvez" (falta uma resposta) e "Futuro". Cada direito mostra porque aparece, quanto pode valer, como pedir e as fontes oficiais.
- **Recupera.** Verificações de dinheiro esquecido: contas paradas, certificados de familiares, faturas pendentes no e-Fatura, voos atrasados, comissões, fidelizações e subscrições que já não usas.
- **IRS do ano.** As deduções que já tens a partir das tuas categorias, quanto falta para cada teto, os prazos e as escolhas que poupam.
- **Trabalho e empresa.** Recibos verdes ou sociedade, com IRS, IRC e Segurança Social lado a lado.
- **Casa.** Prestação do crédito e IMT Jovem; guias para arrendar e comprar.
- **Explica-me isto.** Fotografa uma carta das Finanças ou um contrato e a Lume explica o que diz e o que tens de fazer (no dispositivo, ou com o Claude se escolheres).
- **Para ti.** No Resumo, os prazos e as novidades que importam esta semana, com o valor em destaque.

</details>

> [!TIP]
> **A lei é dados, não código.** As regras de Portugal vivem em [`PacotePT.json`](Lume/Recursos/PacotePT.json): 18 direitos, 13 verificações, 14 prazos e 19 guias, cada um com fonte oficial (Portal das Finanças, Segurança Social, Diário da República, Portal da Habitação, Banco de Portugal…) e data de validade. O que passa da validade aparece marcado "a rever"; o que não tem fonte oficial não entra. O registo do que foi verificado está em [`docs/pacotes/PT-fontes.md`](docs/pacotes/PT-fontes.md).

```mermaid
flowchart LR
    Q["Respostas do questionário"] --> MD{"MotorDeDireitos"}
    J[("PacotePT.json<br/>regras + fontes")] --> MD
    MD -->|"todas as condições verdadeiras"| T["Tens direito"]
    MD -->|"falta um passo"| QS["Quase"]
    MD -->|"falta uma resposta"| TV["Talvez"]
    MD -->|"uma condição falsa"| N["Não aparece"]
```

Uma resposta em falta dá "talvez", nunca um sim ou um não inventado (lógica de três valores).

## Documentos e garantias

<p align="center">
  <img src="docs/screenshots/documentos.png" width="24%" alt="Documentos" />
  <img src="docs/screenshots/perfil-garantias.png" width="24%" alt="Lista de garantias" />
  <img src="docs/screenshots/perfil-detalhe-garantia.png" width="24%" alt="Detalhe de uma garantia" />
  <img src="docs/screenshots/perfil-nova-garantia.png" width="24%" alt="Adicionar uma garantia à mão" />
</p>

- **Documentos.** Digitaliza ou importa faturas, contratos e apólices, organiza-os em pastas e encontra-os pelo que dizem.
- **Garantias.** Sugestão automática ao registar uma despesa grande, já preenchida com o produto, a loja e o valor. Lista ordenada pelas que acabam primeiro, com lembretes do fim da garantia e do prazo de devolução da loja.

## Privacidade e bloqueio

<p align="center">
  <img src="docs/screenshots/perfil.png" width="24%" alt="Perfil" />
  <img src="docs/screenshots/perfil-privacidade.png" width="24%" alt="Definições de privacidade" />
  <img src="docs/screenshots/perfil-dados.png" width="24%" alt="Os teus dados" />
  <img src="docs/screenshots/perfil-tema.png" width="24%" alt="Temas" />
</p>

| | |
|---|---|
| 🍎 **Iniciar sessão com a Apple** | Opcional: só traz o nome. Fica no iPhone, sem conta nem servidor da Lume. |
| 🔒 **Face ID ou código** | A abrir a app, com um atraso configurável depois de ir para segundo plano. |
| 🔑 **Keychain, só neste iPhone** | A chave da Anthropic e o código de bloqueio nunca passam para outro aparelho. |
| 🙈 **Esconder valores** | No widget e no ecrã bloqueado. |
| ☁️ **Só o iCloud da pessoa** | A Lume não tem servidores nem faz analytics. Ver a [política de privacidade](docs/legal/privacidade.md). |
| 📦 **Cópia `.lume`** | Exportar e importar tudo num ficheiro. |

## Em todo o lado

- **Widget** em três tamanhos e no ecrã bloqueado, com controlos de registo rápido.
- **Contas e carteiras** como cartões, com saldo calculado a partir dos movimentos e cor sugerida pelo banco.
- **20 temas**, claros e escuros, com "ouro no branco" como assinatura visual.
- **Acessibilidade.** Dynamic Type, VoiceOver com frases completas e respeito por "Reduzir movimento".
- **Lume Plus** com StoreKit 2. O essencial é grátis; o Plus (mensal ou anual, com uma semana grátis) abre a Lumi completa, o "Explica-me isto", os simuladores, o plano de dívidas e os temas extra.

---

## Arquitetura

```
Lume/
├── Modelos/        @Model SwiftData, compatíveis com CloudKit
├── Dominio/        lógica pura e nonisolated: calculadora do dia, garantias, fecho do mês, direitos, simuladores
├── Interpretacao/  texto, voz e talão para dados estruturados, atrás de um protocolo
├── Dados/          contentor, dados de exemplo, Keychain, notificações, partilha com o widget
├── Interface/      SwiftUI, um separador por pasta, com o tema e os componentes partilhados
├── Intents/        App Intents para a Siri, os Atalhos e o registo automático por Apple Pay
└── Recursos/       PacotePT.json e outras regras em dados
LumeWidget/         WidgetKit
LumeTests/          Swift Testing
docs/               screenshots, documentos legais, App Store e ferramentas
site/               o site público (privacidade, termos, suporte)
```

```mermaid
flowchart TB
    subgraph Interface["Interface (SwiftUI)"]
        H["Resumo"] ~~~ R["Registar"] ~~~ PL["Planear"] ~~~ D["Descobrir"] ~~~ LU["Lumi"]
    end
    subgraph Dominio["Domínio (Swift puro, nonisolated)"]
        CD["CalculadoraDoDia"] ~~~ MD["MotorDeDireitos"] ~~~ AL["AnaliseDaLumi"] ~~~ FM["FechoDoMes"]
    end
    subgraph Interpretacao
        IN["InterpretadorDeDespesas<br/>(protocolo)"]
    end
    subgraph Dados
        SD[("SwiftData + CloudKit")] ~~~ KC["Keychain"] ~~~ WG["Partilha com o widget"]
    end
    Interface --> Dominio
    Interface --> Interpretacao
    Interface --> Dados
    Dados --> Dominio
```

<details>
<summary><b>Princípios</b></summary>

<br>

- **Domínio puro.** A `CalculadoraDoDia`, a `Garantias` e o `FechoDoMes` recebem valores e devolvem valores, sem SwiftUI nem SwiftData. É por isso que se testam facilmente.
- **Interpretação atrás de um protocolo.** O `InterpretadorDeDespesas` tem implementações com Foundation Models, com regras e com o Claude. A fábrica escolhe conforme a disponibilidade e, se uma falhar, entra a seguinte.
- **Regras externas em JSON, não em código.** A duração legal de uma garantia vive em `RegrasDeGarantia.json`, com um valor de reserva se o ficheiro faltar, para nunca bloquear a app e para ser fácil de rever quando a lei mudar.
- **A lei é dados.** Os direitos de cada país chegam num pacote JSON com condições declarativas (`{"menorQue":["idade","36"]}`), nunca código.
- **Nada de estado derivado guardado.** Saldos e totais são sempre calculados a partir dos movimentos.
- **Dinheiro em `Decimal`**, criado sempre a partir de texto e formatado pela região do iPhone, na moeda escolhida no Perfil (em pt-PT: `1 092,90 €`). A Lume não converte valores; o Descobrir fala sempre em euros.
- **Duas línguas.** Português de Portugal é a língua de origem e há tradução completa para inglês (`Localizable.xcstrings`, `InfoPlist.xcstrings` e o catálogo do widget). O interpretador por regras percebe frases nas duas, e os modelos respondem na língua da app.

</details>

## Testes

**352 testes** com Swift Testing, num calendário fixo em `Europe/Lisbon` e com a app em pt-PT.

<details>
<summary><b>O que cobrem</b></summary>

<br>

O início e o fim do mês; meses de 28, 30 e 31 dias; dias sem gastos; gastos acima do limite; o ritmo sem as contas fixas; recorrentes que não podem contar duas vezes; garantias perto do fim e já expiradas; a interpretação de frases, a leitura de talões e o mapeamento das respostas dos modelos; o motor de direitos (lógica de três valores); os simuladores de IRS, IRC e crédito; o plano de dívidas; a moeda e a formatação por região; o que é do Lume Plus; a Lumi (perceber o pedido, análise, repartição ao cêntimo, cancelamento e o que muda ao aplicar); as perguntas do mês; o código de bloqueio; o nome que vem da Apple; a cópia de segurança; o esquema pronto para o iCloud; e a coerência do pacote PT (toda a regra confirmada tem fonte oficial).

</details>

```sh
xcodebuild test -project Lume.xcodeproj -scheme Lume \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

## Correr o projeto

1. Abre `Lume.xcodeproj` no **Xcode 27**.
2. Escolhe o simulador do **iPhone 18 Pro** e carrega em ⌘R.
3. Em DEBUG, uma base vazia é preenchida com dados de exemplo portugueses.

<details>
<summary><b>Argumentos de arranque úteis (só em DEBUG)</b></summary>

<br>

| Argumento | Para quê |
|---|---|
| `-abrir lume://descobrir/irs` | Abre logo um ecrã (sem o alerta "Abrir na Lume?" do `openurl`) |
| `-documentosDeExemplo` | Preenche os Documentos |
| `-ligarIRS` | Liga as categorias sugeridas ao IRS |
| `-abrirExplicacao` | Abre a folha ⓘ do ecrã |
| `-semNotificacoes` | Não pede autorização de notificações |
| `-AppleLanguages "(en)"` | Corre em inglês |

</details>

No simulador não há Apple Intelligence nem Face ID por omissão: a interpretação usa a alternativa por regras e o bloqueio testa-se no menu **Features → Face ID**. Para testar compras, o esquema partilhado já aponta para `Lume.storekit`.

## Documentação

| Documento | Para quê |
|---|---|
| [**Lançar na App Store**](docs/LANCAMENTO.md) | O caminho do código até à loja, passo a passo |
| [Política de privacidade](docs/legal/privacidade.md) | pt-PT e en, a publicar no site |
| [Termos de utilização](docs/legal/termos.md) | pt-PT e en |
| [Textos da App Store](docs/app-store/metadados.md) | Nome, subtítulo, descrição, palavras-chave, subscrições |
| [Questionários da App Store](docs/app-store/questionarios.md) | Privacidade, classificação etária, encriptação, notas para a revisão |
| [Fontes do pacote PT](docs/pacotes/PT-fontes.md) | De onde vem cada regra do Descobrir |
| [`site/`](site/) | O site público, gerado a partir de `docs/legal` com `python3 -I site/gerar.py` |

<br>

<p align="center">
  <img src="Lume/Assets.xcassets/Lumi3D-repouso.imageset/lumi-repouso.png" width="72" alt="A Lumi">
  <br>
  <sub>Feita em Portugal, com cuidado.</sub>
</p>

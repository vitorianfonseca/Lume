# Lume — Tudo sobre dinheiro: plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Acrescentar ao Lume:
- o separador Descobrir, com 10 temas;
- um motor de direitos com o pacote de regras de Portugal e um questionário adaptativo;
- Recupera, IRS a partir dos movimentos, e Trabalho e empresa;
- o segmento Dívidas no Planear e Casa;
- guias de Momentos de vida, Contratos, Proteção e Poupar, e o Explica-me isto;
- uma nova organização dos separadores, com o Resumo no meio e o Perfil no avatar.

**Architecture:**
- Toda a lógica é Swift puro e `nonisolated` em `Lume/Dominio/Direitos/`, testada com Swift Testing.
- As regras, perguntas, prazos e guias vêm de `Lume/Recursos/Pacotes/PT.json`, lido por um motor genérico com condições declarativas e lógica de três valores (sim, não, não sei).
- O estado da pessoa (respostas, verificações, dívidas) vive em novos `@Model` SwiftData compatíveis com CloudKit.
- A interface fica em `Lume/Interface/Descobrir/` e reutiliza os componentes do Lume.

**Tech Stack:** Swift 6, SwiftUI, SwiftData + CloudKit, Swift Testing, Vision, Foundation Models, UserNotifications. Xcode 27, iOS 27.

**Spec:** `docs/superpowers/specs/2026-10-25-lume-tudo-sobre-dinheiro-design.md`

## Global Constraints

**Navegação**
- Ordem dos separadores: **Movimentos · Planear · Resumo · Descobrir · (+) Registar**.
- A app continua a abrir no Registar.
- O Perfil abre a partir do avatar no Resumo.

**Regras e informação**
- Uma regra com `estado: "porConfirmar"` **nunca** aparece na interface.
- Uma regra com `validaAte` anterior a hoje aparece com a etiqueta "A rever".
- Cada direito, verificação, prazo e guia visível mostra a fonte (título e link) e a data `revistoEm`.
- As estimativas de valor são sempre intervalos ou "até X €", com o texto "estimativa, confirma na fonte oficial".
- O tom é de informação, não de aconselhamento. Nos temas de empresa aparece a frase "Em casos complexos, fala com um contabilista certificado."
- O Lume não entra em portais do Estado nem em bancos, não guarda credenciais e não submete nada.

**Privacidade**
- As respostas do questionário e o cálculo dos direitos nunca saem do iPhone.
- O Explica-me isto usa Vision e Foundation Models no dispositivo. Só envia para o Claude se já houver uma chave configurada e a pessoa tocar explicitamente em "Usar o Claude".

**Código e dados**
- Dinheiro sempre em `Decimal`, criado a partir de texto com `Locale(identifier: "en_US_POSIX")`.
- Formatação com o `FormatadorDeMoeda` que já existe.
- Os novos `@Model` têm todas as propriedades com valor por omissão ou opcionais, e relações inversas (CloudKit).
- Entram em `ContentorDeDados.esquema` e na cópia de segurança `.lume`.
- Textos novos em português de Portugal, no tom da app ("tu"), como literais de `Text` (localizáveis mais tarde).
- Testes num calendário fixo em `Europe/Lisbon`, como em `GarantiasTests`.

**Commits:** num ramo `feature/descobrir`, criado a partir de `main`. Nada é enviado para o GitHub sem a autora pedir.

## Review Focus

1. **Resposta "não sei".** Um direito cuja condição depende de uma resposta "não sei" aparece em **Talvez**, nunca em "Tens direito", e nunca é escondido. O teste está na Task 3.
2. **Aniversários no limite.** Quem faz 35 anos hoje já não cumpre `idade <= 34`. Uma condição `idade < 36` passa até à véspera dos 36 anos. A idade é calculada em Europe/Lisbon. O teste está na Task 1.
3. **Pacote em falta ou malformado.** A app não rebenta. O Descobrir mostra "Não foi possível carregar as regras" e o motor devolve resultados vazios. O teste está na Task 2.
4. **Cópias de segurança antigas.** Importar um `.lume` de antes desta versão funciona, e os modelos novos ficam vazios. Os modelos novos sobrevivem a exportar e importar. O teste está na Task 7.
5. **Prazos anuais na viragem do ano.** O prazo do e-Fatura (fim de fevereiro), visto a 15 de dezembro, aponta para fevereiro do ano seguinte. Um prazo de hoje conta como "hoje" e não como passado. O teste está na Task 4.

---

## Phase 0: arrumar a casa

### Task 0: Cópia de segurança `.lume` estável e no ramo

**Files:**
- Modify: `LumeTests/GestorDeCopiaDeSegurancaTests.swift`
- Commit: the existing uncommitted files (`Lume/Dados/GestorDeCopiaDeSeguranca.swift`, `Lume/Dominio/CopiaDeSeguranca.swift`, the `Lume/Modelos/*.swift` changes, `Lume/Info.plist`, `Lume/Interface/Definicoes/DefinicoesView.swift`) together with the spec and this plan

- [ ] **Step 1:** Create the branch: `git checkout -b feature/descobrir`.
- [ ] **Step 2:** In the suite, replace `novoContexto() -> ModelContext` with a stored property: `private let contentor: ModelContainer`, created in `init() throws` with the same in-memory configuration. Each test uses `contentor.mainContext`. This keeps the container alive, which is the cause of the `EXC_BREAKPOINT` crash in SwiftData.
- [ ] **Step 3:** Run all the tests:
  `xcodebuild -project Lume.xcodeproj -scheme Lume -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test`
  Expected: `** TEST SUCCEEDED **`, with 98 tests passing (the 6 collateral failures disappear).
- [ ] **Step 4:** Commit:
  `git add -A ':!Icon?' && git commit -m "Cópia de segurança .lume: exportar e importar, com testes estáveis"`

---

## Phase 1: pacote de regras, motor e questionário (domínio)

### Task 1: Condições com três valores e respostas

**Files:**
- Create: `Lume/Dominio/Direitos/Condicao.swift`
- Create: `Lume/Dominio/Direitos/Respostas.swift`
- Test: `LumeTests/CondicaoTests.swift`

**Interfaces:**
- Produces:
  - `enum ValorDeResposta: Codable, Hashable { case texto(String), numero(Decimal), booleano(Bool), opcoes([String]), data(Date), naoSei }`.
  - `struct Respostas: Codable, Hashable`, with:
    - `var valores: [String: ValorDeResposta]`;
    - `subscript(_ campo: String) -> ValorDeResposta?`;
    - `func comDerivados(hoje: Date, calendario: Calendar) -> Respostas`. This adds `idade` (`.numero`) from `dataDeNascimento` (`.data`), counting whole years.
  - `enum Verdade { case sim, nao, desconhecido }`, with `&&`, `||` and `!` operators. Any operand `desconhecido` gives `desconhecido`, except `nao && x == nao` and `sim || x == sim`.
  - `indirect enum Condicao: Decodable, Hashable`, with cases `todas([Condicao])`, `alguma([Condicao])`, `nao(Condicao)`, `igual(campo: String, valor: String)`, `em(campo: String, valores: [String])`, `contem(campo: String, valor: String)` (for `opcoes`), `menorQue(campo: String, valor: Decimal)`, `maiorOuIgual(campo: String, valor: Decimal)`, `verdadeiro(campo: String)`, `respondido(campo: String)`.
    - Its JSON is `{"todas":[...]}`, `{"igual":["situacao","estudante"]}`, `{"menorQue":["idade","36"]}`, and so on.
  - `func avaliar(_ r: Respostas) -> Verdade`. A missing field or `.naoSei` gives `.desconhecido`. `respondido` gives `.sim` or `.nao`, never `.desconhecido`.

- [ ] **Step 1: Write the failing tests:**
  - `idadeNoDiaDosAnos`: born 2026-10-25 minus 35 years, `hoje = 2026-10-25`, gives `idade == 35`; the day before gives `34`.
  - `menorQueNoLimite`: `{"menorQue":["idade","36"]}` gives `.sim` for 35 and `.nao` for 36.
  - `naoSeiDaDesconhecido`: `{"igual":["habitacao","arrendada"]}` with `habitacao: .naoSei` gives `.desconhecido`.
  - `curtoCircuito`: `todas([nao-cumprida, desconhecida])` gives `.nao`; `alguma([cumprida, desconhecida])` gives `.sim`.
  - `decodificaJSON`: a nested `todas`/`alguma`/`nao` decodes to the expected cases.
- [ ] **Step 2:** Run `-only-testing:LumeTests/CondicaoTests`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: "Condições declarativas com sim, não e não sei".

### Task 2: O pacote de país (formato e carregamento)

**Files:**
- Create: `Lume/Dominio/Direitos/PacoteDePais.swift`
- Create: `Lume/Dominio/Direitos/CarregadorDePacote.swift`
- Create: `Lume/Recursos/Pacotes/PT.json` (start with the skeleton plus 2 example rules; Phase 3 fills it in)
- Test: `LumeTests/PacoteDePaisTests.swift`

**Interfaces:**
- Consumes: `Condicao`, `Respostas` (Task 1).
- Produces:
  - `nonisolated struct PacoteDePais: Decodable, Sendable`, with:
    - `pais: String`, `versao: Int`, `revistoEm: String`;
    - `parametros: [String: Decimal]` (decoded from strings in `en_US_POSIX`);
    - `perguntas: [Pergunta]`, `direitos: [Direito]`, `verificacoes: [Verificacao]`, `prazos: [PrazoAnual]`, `guias: [Guia]`.
  - `struct Fonte: Codable, Hashable { titulo: String; url: URL }`.
  - `enum EstadoDaRegra: String, Codable { confirmada, porConfirmar }`.
  - `struct Direito: Decodable, Identifiable`, with:
    - `id`, `tema: Tema`, `titulo`, `resumo`;
    - `condicao: Condicao`, `quase: [CondicaoQuase]`, `futuro: Condicao?`;
    - `estimativa: Estimativa?`, `passos: [String]`, `documentos: [String]`, `prazo: String?`;
    - `fontes: [Fonte]`, `revistoEm: String`, `validaAte: String?`, `estado: EstadoDaRegra`.
  - `struct CondicaoQuase: Decodable { condicao: Condicao; passoEmFalta: String }`.
  - `struct Estimativa: Decodable { minimo: Decimal?; maximo: Decimal; periodo: String }`.
  - `enum Tema: String, Codable, CaseIterable`, with cases `apoios, recupera, irs, trabalho, casa, poupar, momentos, contratos, protecao, explica`. It also has `titulo: String` and `simbolo: String` (SF Symbol).
  - `struct Verificacao: Decodable, Identifiable`, with:
    - `id`, `titulo`, `porque`, `comoVerificar: [String]`;
    - `valorPossivel: Estimativa?`, `mostrarSe: Condicao?`;
    - `fontes`, `revistoEm`, `validaAte`, `estado`.
  - `struct PrazoAnual: Decodable, Identifiable`, with:
    - `id`, `titulo`, `detalhe`, `mes: Int`, `dia: Int`;
    - `ultimoDiaDoMes: Bool = false`, `mostrarSe: Condicao?`;
    - `fontes`, `revistoEm`, `estado`.
  - `struct Guia: Decodable, Identifiable`, with:
    - `id`, `tema`, `titulo`, `resumo`;
    - `seccoes: [Seccao(titulo, texto)]`, `checklist: [String]`;
    - `fontes`, `revistoEm`, `validaAte`, `estado`.
  - `enum CarregadorDePacote { static func carregar(_ dados: Data) throws -> PacoteDePais; static let portugal: Result<PacoteDePais, Error> }`. It reads `Pacotes/PT.json` from the bundle once and never crashes.
  - `struct Pergunta: Decodable, Identifiable`, with:
    - `id`, `bloco: String`, `texto`, `ajuda: String?`;
    - `tipo: TipoDePergunta` (`.escolha`, `.multipla`, `.numero`, `.data`, `.simNao`);
    - `opcoes: [Opcao(id, texto)]`, `mostrarSe: Condicao?`;
    - `permiteNaoSei: Bool = true`.
  - `extension PacoteDePais { func visiveis<T>(_ itens: [T]) -> [T] }`, for every type with `estado`, through a `protocol RegraPublicada { var estado: EstadoDaRegra { get }; var validaAte: String? { get } }`. It filters out `porConfirmar`.
  - `func aRever(hoje: Date) -> Bool` on `RegraPublicada`: `validaAte` (yyyy-MM-dd) is earlier than today.

- [ ] **Step 1: Write the failing tests:**
  - `carregaPacoteMinimo` decodes an inline JSON with 1 confirmed direito and 1 `porConfirmar`. It checks `pacote.visiveis(pacote.direitos).map(\.id) == ["a"]` and that `parametros["IAS"] == Decimal(string: "537.13")`.
  - `jsonMalformadoLancaErro` checks `#expect(throws: (any Error).self) { try CarregadorDePacote.carregar(Data("{".utf8)) }`.
  - `regraExpiradaFicaARever` checks that `validaAte: "2026-06-30"` with `hoje = 2026-10-25` gives `aRever == true`, and `"2026-12-31"` gives `false`.
  - `pacoteDaAppCarrega` checks that `CarregadorDePacote.portugal` is `.success` and that `pais == "PT"`.
- [ ] **Step 2:** Run `-only-testing:LumeTests/PacoteDePaisTests`. Expected: build failure because the types don't exist.
- [ ] **Step 3:** Implement the types and loader. Add `PT.json` to the bundle (the `Lume/Recursos` folder is already synchronised).
- [ ] **Step 4:** Run the tests. Expected: PASS.
- [ ] **Step 5:** Commit: "Pacote de país: formato, carregamento e regras por confirmar escondidas".

### Task 3: Motor de direitos e questionário

**Files:**
- Create: `Lume/Dominio/Direitos/MotorDeDireitos.swift`
- Create: `Lume/Dominio/Direitos/Questionario.swift`
- Test: `LumeTests/MotorDeDireitosTests.swift`

**Interfaces:**
- Consumes: Tasks 1 and 2 (including `Pergunta`, defined in Task 2).
- Produces:
  - `struct ResultadoDeDireito: Identifiable { direito: Direito; passoEmFalta: String?; aRever: Bool }`.
  - `struct ResultadoDosDireitos { temDireito, quase, talvez, futuro: [ResultadoDeDireito]; var valorEstimadoMaximo: Decimal }`. The value is the sum of `estimativa.maximo` over `temDireito`, annualised: `periodo` is "mes" (×12), "ano" or "unico".
  - `enum MotorDeDireitos { static func avaliar(_ pacote: PacoteDePais, respostas: Respostas, hoje: Date, calendario: Calendar) -> ResultadoDosDireitos }`. It works in this order:
    1. it ignores `porConfirmar` rules;
    2. if `condicao` is `.sim`, the direito goes to `temDireito`;
    3. if it is `.desconhecido`, it goes to `talvez`;
    4. if it is `.nao`, the first `quase` entry that gives `.sim` puts it in `quase`, with its `passoEmFalta`;
    5. otherwise, if `futuro` gives `.sim`, it goes to `futuro`.
  - `enum Questionario`, with:
    - `static func visiveis(_ pacote: PacoteDePais, _ r: Respostas) -> [Pergunta]`. A question is visible when it has no `mostrarSe` or its `mostrarSe` gives `.sim`; `.desconhecido` hides it.
    - `static func seguinte(...) -> Pergunta?`, the first visible unanswered question.
    - `static func progresso(...) -> Double`, answered visible questions divided by visible questions.
    - `static func blocos(...) -> [(bloco: String, total: Int, respondidas: Int)]`.

- [ ] **Step 1: Write the failing tests.** Use an inline pack with 4 rules, a "Porta 65"-style rule (`idade<36 && habitacao==arrendada`) and a "quase" rule (`contratoRegistado == true` → "Regista o contrato nas Finanças"):
  - `temDireitoQuandoTudoCumpre`.
  - `naoSeiVaiParaTalvez`: `habitacao: .naoSei` puts the direito in `talvez` and not in `temDireito`, and it is not missing.
  - `quaseComPassoEmFalta`: `passoEmFalta == "Regista o contrato nas Finanças"`.
  - `porConfirmarNuncaAparece`: the id is absent from all four lists.
  - `valorAnualizado`: `estimativa.maximo = 100` with `periodo = "mes"` gives `valorEstimadoMaximo == 1200`.
  - `perguntaEscondidaPorRamo`: "tens filhos?" = não hides "quantos filhos?"; `progresso` ignores hidden questions.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: "Motor de direitos: tens direito, quase, talvez e futuro".

### Task 4: Prazos, "Para ti" e notificações de prazos

**Files:**
- Create: `Lume/Dominio/Direitos/CalendarioDePrazos.swift`
- Create: `Lume/Dominio/Direitos/ParaTi.swift`
- Create: `Lume/Dados/NotificadorDePrazos.swift`
- Test: `LumeTests/CalendarioDePrazosTests.swift`
- Test: `LumeTests/ParaTiTests.swift`

**Interfaces:**
- Produces:
  - `struct PrazoMarcado: Identifiable { prazo: PrazoAnual; data: Date; diasAte: Int }`.
  - `enum CalendarioDePrazos { static func proximos(_ pacote: PacoteDePais, respostas: Respostas, hoje: Date, calendario: Calendar, limite: Int = 10) -> [PrazoMarcado] }`. The next occurrence is on or after today (a deadline today has `diasAte == 0`). `ultimoDiaDoMes` uses the last day of that month. It respects `mostrarSe`, where `.desconhecido` counts as showing. Results are sorted by date.
  - `enum TipoDeAviso { case prazo, recuperar, novidade }`; `struct AvisoParaTi: Identifiable { id: String; tipo; titulo; detalhe; destino: Tema }`.
  - `enum ParaTi { static func escolher(prazos: [PrazoMarcado], verificacoesPorVer: [Verificacao], novidades: [ResultadoDeDireito], maximo: Int = 3) -> [AvisoParaTi] }`. The order is:
    1. deadlines with `diasAte <= 14`, nearest first;
    2. new direitos;
    3. pending checks with `valorPossivel`, highest maximum first;
    4. other deadlines.
  - `@MainActor enum NotificadorDePrazos { static func agendar(_ prazos: [PrazoMarcado]) async }`. It uses the `"prazo-"` prefix and follows the pattern of `NotificadorDeGarantias`. It sends notices 7 days before and on the day, at 10:00, for the next 60 days, rescheduling from scratch.

- [ ] **Step 1: Write the failing tests:**
  - `prazoDeFevereiroVistoEmDezembro`: e-Fatura on `mes: 2, ultimoDiaDoMes: true`, seen on 2026-12-15, falls on 2027-02-28.
  - `prazoDeHojeEHoje`: today's deadline has `diasAte == 0`.
  - `escondePorRamo`: a deadline with `mostrarSe: verdadeiro(trabalhaPorContaPropria)` and the answer `false` does not appear.
  - `paraTiOrdem`: a deadline in 3 days comes before a new direito, which comes before a check with value; at most 3 items.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: "Prazos anuais, avisos Para ti e notificações de prazos".

### Task 5: IRS a partir dos movimentos

**Files:**
- Create: `Lume/Dominio/Direitos/DeducoesDoIRS.swift`
- Modify: `Lume/Modelos/Categoria.swift` (add `var deducaoRaw: String?`)
- Test: `LumeTests/DeducoesDoIRSTests.swift`

**Interfaces:**
- Produces:
  - `enum TipoDeDeducao: String, Codable, CaseIterable`, with cases `saude, educacao, rendas, gerais, ivaFatura, ppr` and properties `titulo` and `simbolo`.
  - `Categoria.deducao: TipoDeDeducao?`, stored in `deducaoRaw`.
  - `struct DespesaParaIRS { tipo: TipoDeDeducao; valor: Decimal; data: Date }`.
  - `struct LinhaDeDeducao: Identifiable { tipo; despesa: Decimal; deducao: Decimal; teto: Decimal?; faltaParaOTeto: Decimal? }`.
  - `enum DeducoesDoIRS`, with:
    - `static func calcular(_ despesas: [DespesaParaIRS], ano: Int, parametros: [String: Decimal], calendario: Calendar) -> [LinhaDeDeducao]`.
      - It reads, for each type, `irs.<tipo>.taxa` and `irs.<tipo>.teto` from `parametros`. A type without a rate in the pack is left out.
      - `deducao = min(despesa × taxa, teto)`.
      - `faltaParaOTeto = max(0, teto/taxa − despesa)`.
      - Only the dates of that year count.
    - `static func sugestao(paraCategoria nome: String) -> TipoDeDeducao?`. It compares diacritic-insensitively: "Saúde" → `.saude`, "Educação" → `.educacao`, "Restauração" → `.ivaFatura`; any other name → `nil`.

- [ ] **Step 1: Write the failing tests:**
  - `aplicaTaxaETeto`: `saude` taxa 0.15, teto 1000; 2000 € of expenses gives a deduction of 300 and `faltaParaOTeto == 4666.67` (rounded to cents).
  - `semParametroNaoCalcula`: a type without parameters does not appear.
  - `soOAnoPedido`: an expense from 2025 does not count for 2026.
  - `sugestaoPorNome`: "saude" (no accent) → `.saude`; "Lazer" → `nil`.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement. The new optional property on `Categoria` is compatible with CloudKit.
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: "IRS: deduções do ano a partir dos movimentos".

### Task 6: Simuladores (atividade, casa, dívidas)

**Files:**
- Create: `Lume/Dominio/Direitos/SimuladorDeAtividade.swift`
- Create: `Lume/Dominio/Direitos/SimuladorDeCasa.swift`
- Create: `Lume/Dominio/Direitos/PlanoDeDividas.swift`
- Test: `LumeTests/SimuladoresTests.swift`

**Interfaces:**
- Produces:
  - **`SimuladorDeAtividade`**
    - `struct EntradaDeAtividade { faturacaoAnual: Decimal; despesasAnuais: Decimal; primeiroAno: Bool }`.
    - `struct ResultadoDeAtividade { rendimentoTributavel, segurancaSocial, irsEstimado, liquido: Decimal; reservaMensal: Decimal; pressupostos: [String] }`.
    - `enum SimuladorDeAtividade`, with:
      - `static func recibosVerdes(_ e: EntradaDeAtividade, parametros: [String: Decimal]) -> ResultadoDeAtividade?`. It returns `nil` if a parameter is missing. It works as follows:
        - `rendimentoTributavel` = faturação × `atividade.coeficienteServicos`;
        - Segurança Social = 0 in the first year; otherwise faturação × `ss.independente.baseIncidencia` × `ss.independente.taxa`;
        - IRS through the progressive brackets `irs.escalao.N.limite` / `irs.escalao.N.taxa` (N = 1…), applied to the taxable income;
        - `reservaMensal = (SS + IRS) / 12`.
      - `static func sociedade(_ e: EntradaDeAtividade, parametros:) -> ResultadoDeAtividade?`. The profit is faturação − despesas; IRC is `irc.taxaPME` up to `irc.limitePME` and `irc.taxaNormal` above it; `pressupostos` say that the salary and dividends are not simulated.
  - **`SimuladorDeCasa`**
    - `static func prestacao(capital: Decimal, taxaAnual: Decimal, anos: Int) -> Decimal`, using the French amortisation formula (rounded to cents).
    - `static func imtJovemIsento(preco: Decimal, idade: Int, primeiraHabitacao: Bool, parametros:) -> Bool?`, using `imt.jovem.limiteIsencaoTotal` and `idade <= imt.jovem.idadeMaxima`.
  - **`PlanoDeDividas`**
    - `struct DividaParaPlano { id: UUID; saldo: Decimal; taxaAnual: Decimal; prestacao: Decimal }`.
    - `enum MetodoDeDividas { case bolaDeNeve, avalanche }`.
    - `enum PlanoDeDividas`, with:
      - `static func simular(_ d: [DividaParaPlano], extraMensal: Decimal, metodo:, inicio: Date, calendario:) -> (meses: Int, jurosTotais: Decimal, dataLivre: Date)?`. It returns `nil` if any payment doesn't cover the interest, with a limit of 600 months. Snowball orders by smallest balance; avalanche by highest rate. The payment of a debt that has been paid off moves to the next one.
      - `static func custoReal(preco: Decimal, prestacao: Decimal, numero: Int) -> (total: Decimal, extra: Decimal)`.

- [ ] **Step 1: Write the failing tests:**
  - `prestacaoConhecida`: capital 150000, 3% a year, 30 years gives `632.41` (French formula, rounded).
  - `custoRealParcelas`: 3 × 42.33 for a price of 120 gives `total == 126.99` and `extra == 6.99`.
  - `avalancheMenosJuros`: two debts (1000 € at 20%, 3000 € at 5%), with 50 € extra a month; avalanche has `jurosTotais` lower than snowball.
  - `prestacaoQueNaoCobreJuros`: the result is `nil`.
  - `recibosVerdesPrimeiroAnoSemSS`: with test parameters, `segurancaSocial == 0` when `primeiroAno`.
  - `semParametrosDaNil`: `recibosVerdes` with empty parameters is `nil`.
  - `imtJovemNoLimite`: a price equal to the limit is exempt; the limit plus 1 cent is not.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: PASS.
- [ ] **Step 5:** Commit: "Simuladores: recibos verdes vs sociedade, casa e plano de dívidas".

### Task 7: Novos modelos e cópia de segurança

**Files:**
- Create: `Lume/Modelos/PerfilFinanceiro.swift`
- Create: `Lume/Modelos/EstadoDeVerificacao.swift`
- Create: `Lume/Modelos/Divida.swift`
- Modify: `Lume/Dados/ContentorDeDados.swift` (`esquema`)
- Modify: `Lume/Dominio/CopiaDeSeguranca.swift`
- Modify: `Lume/Dados/GestorDeCopiaDeSeguranca.swift`
- Test: `LumeTests/GestorDeCopiaDeSegurancaTests.swift` (add cases)

**Interfaces:**
- Produces:
  - `@Model final class PerfilFinanceiro { var id = UUID(); var respostasJSON: Data = Data(); var atualizadoEm = Date.now; var direitosVistos: [String] = []; var respostas: Respostas { get set } }`. The `respostas` property is computed and encodes to JSON. There is a single one, obtained with `static func atual(em: ModelContext) -> PerfilFinanceiro`, which creates it if it doesn't exist.
  - `@Model final class EstadoDeVerificacao { var idDaVerificacao = ""; var estadoRaw = "porVer"; var atualizadoEm = Date.now }`, with `enum EstadoDaVerificacao: String { porVer, feito, naoSeAplica }`.
  - `@Model final class Divida`, with:
    - `var id = UUID()`, `var nome = ""`, `var tipoRaw = "credito"`;
    - `var saldo: Decimal = 0`, `var taxaAnual: Decimal = 0`, `var prestacao: Decimal = 0`, `var diaDoMes = 1`;
    - `var precoOriginal: Decimal?`, `var prestacoesEmFalta: Int?`, `var criadaEm = Date.now`;
    - `enum TipoDeDivida: String, CaseIterable { credito, cartao, fracionado, habitacao, outro }`.
  - `CopiaDeSeguranca` gains the optional arrays `perfis`, `verificacoes` and `dividas`, decoded with `decodeIfPresent`.

- [ ] **Step 1: Write the failing tests:**
  - `dividaSobrevive`: export and import keep `nome`, `saldo` and `taxaAnual`.
  - `perfilSobrevive`: the answers `idade` and `habitacao` come back the same.
  - `copiaAntigaSemCamposNovos`: a backup JSON without the new keys imports with 0 debts and doesn't throw.
- [ ] **Step 2:** Run `-only-testing:LumeTests/GestorDeCopiaDeSegurancaTests`. Expected: FAIL.
- [ ] **Step 3:** Implement and register the models in `esquema`.
- [ ] **Step 4:** Run all the tests. Expected: PASS.
- [ ] **Step 5:** Commit: "Modelos de perfil, verificações e dívidas, incluídos na cópia de segurança".

---

## Phase 2: nova organização e Descobrir (interface)

UI tasks have no unit tests. Their check is the build, plus simulator screenshots of each new screen (Resumo, Descobrir and each theme), in light and dark mode, compared against `Tema` and `Componentes`.

### Task 8: Separadores e Perfil no avatar

**Files:**
- Modify: `Lume/Interface/RaizView.swift`
- Modify: `Lume/Interface/Hoje/HojeView.swift`
- Create: `Lume/Interface/Descobrir/DescobrirView.swift` (temporary placeholder; Task 9 fills it in)

**Interfaces:**
- Produces:
  - `RaizView.Separador`: `movimentos, planear, resumo, descobrir, registar`.
  - The bar shows them in this order, with the symbols "list.bullet", "creditcard", "house", "sparkle.magnifyingglass" (Descobrir) and `BotaoRegistar` at the end.
  - `HojeView` gains `aoAbrirPerfil: () -> Void`.
  - `RaizView` presents `DefinicoesView(abrirRendimento:)` in a `.sheet` with a `NavigationStack` and a close button. `aoDefinirRendimento` opens that sheet with `abrirRendimento = true`.
  - The `lume://descobrir` link opens the Descobrir tab.

- [ ] **Step 1:** Change `Separador` and `itens` in `BarraDeSeparadores`. Update the comment "o + fica sempre no centro" to the new order.
- [ ] **Step 2:** Put a 36 pt `AvatarDeIniciais` in the `acessorio` of the Resumo's `CabecalhoDeEcra`, with `.accessibilityLabel("Perfil")`. It calls `aoAbrirPerfil`.
- [ ] **Step 3:** In `RaizView`, add `@State abrirPerfil` and the sheet.
- [ ] **Step 4:** Build and screenshot the Resumo, the bar and the open Perfil (`xcrun simctl io … screenshot`). Expected: Resumo in the middle, (+) on the right, Perfil opens and the Rendimento goes straight to the editor.
- [ ] **Step 5:** Commit: "Separadores: Resumo no meio, Descobrir, Perfil no avatar".

### Task 9: Hub Descobrir, componentes de regra e "Para ti" no Resumo

**Files:**
- Modify: `Lume/Interface/Descobrir/DescobrirView.swift`
- Create: `Lume/Interface/Descobrir/ComponentesDeDescobrir.swift`
- Create: `Lume/Interface/Descobrir/EstadoDoDescobrir.swift`
- Modify: `Lume/Interface/Hoje/HojeView.swift` (the "Para ti" card)

**Interfaces:**
- Consumes: Tasks 1–7.
- Produces:
  - **`@MainActor @Observable final class EstadoDoDescobrir`**
    - Properties: `pacote: PacoteDePais?`, `erro: String?`, `resultado: ResultadoDosDireitos`, `prazos: [PrazoMarcado]`, `paraTi: [AvisoParaTi]`.
    - `func recalcular(perfil: PerfilFinanceiro, estados: [EstadoDeVerificacao], hoje: Date)`.
    - It is injected with `.environment` from `RaizView`. It recalculates when it appears, when the answers change and when the date changes.
  - **Components in `ComponentesDeDescobrir.swift`:**
    - `RodapeDeFontes(fontes: [Fonte], revistoEm: String, aRever: Bool)` shows "Fonte: …", "Revisto em …" and the "A rever" label in `Tema.aviso`.
    - `EtiquetaDeEstimativa(_ e: Estimativa)` shows "até 1 200 €/ano · estimativa".
    - `CartaoDeTema(tema: Tema, subtitulo: String)` uses `.cartao()`.
    - `AvisoInformativo()` shows "Isto é informação, não aconselhamento. Confirma sempre na fonte oficial."
  - **`DescobrirView`**, from top to bottom:
    - `CabecalhoDeEcra(legenda: "O mundo à volta do teu dinheiro", titulo: "Descobrir")`;
    - a highlight card in `cartaoCafe()` with "Encontrámos até X € para ti", or the questionnaire progress and a "Continuar" button;
    - "Próximos prazos" (3 rows);
    - the grid of the 10 `CartaoDeTema` in 2 columns;
    - if `erro` is set, an `EstadoVazio` with "Não foi possível carregar as regras".
  - **Resumo:** a "Para ti" card shows `paraTi` (up to 3 rows, tap → Descobrir tab on the theme), and is hidden if empty.

- [ ] **Step 1:** Implement `EstadoDoDescobrir` and the components.
- [ ] **Step 2:** Implement `DescobrirView` with navigation to each theme's view (placeholders `EmBreveView` until each task creates the real one).
- [ ] **Step 3:** Add the "Para ti" card to `HojeView`.
- [ ] **Step 4:** Build and screenshot the Descobrir and Resumo screens, in light and dark mode. Rename the `PT.json` file temporarily and confirm that the error screen appears without crashing.
- [ ] **Step 5:** Commit: "Descobrir: hub, componentes de fonte e cartão Para ti".

### Task 10: Questionário e Apoios e direitos

**Files:**
- Create: `Lume/Interface/Descobrir/QuestionarioView.swift`
- Create: `Lume/Interface/Descobrir/ApoiosView.swift`
- Create: `Lume/Interface/Descobrir/DetalheDoDireitoView.swift`

**Interfaces:**
- Consumes: `Questionario`, `MotorDeDireitos`, `PerfilFinanceiro`, the components from Task 9.
- Produces:
  - **`QuestionarioView`**
    - It shows one question per screen, with a progress bar per block, "Voltar", and "Não sei" whenever `permiteNaoSei` is set.
    - It saves to `PerfilFinanceiro` after each answer.
    - When it finishes, it shows "Feito" with the totals.
    - The answers can be reviewed by block through "Rever respostas".
  - **`ApoiosView`**
    - A `SeletorSegmentado` with "Tens direito · Quase · Talvez · Futuro" and counters.
    - Each row shows the title, the estimate and an arrow.
    - The "Quase" segment shows `passoEmFalta`.
    - The `talvez` segment says "Responde a X para saber".
  - **`DetalheDoDireitoView`** shows:
    - the summary;
    - "Porque aparece" (the answers that counted, shown as plain text from the conditions' fields);
    - the estimate, steps, documents and deadline;
    - a "Abrir site oficial" button (`openURL`);
    - `RodapeDeFontes` and `AvisoInformativo`.

- [ ] **Step 1:** Implement the three views.
- [ ] **Step 2:** Build, run, and do the whole questionnaire with test answers. Screenshot a question, the "Não sei" option, the four segments and a detail screen.
- [ ] **Step 3:** Commit: "Questionário adaptativo e Apoios e direitos".

### Task 11: Recupera e IRS

**Files:**
- Create: `Lume/Interface/Descobrir/RecuperaView.swift`
- Create: `Lume/Interface/Descobrir/IRSView.swift`
- Modify: `Lume/Interface/Definicoes/DefinicoesView.swift` (in each category's edit screen, a "Conta no IRS como" picker with `TipoDeDeducao` + "Não conta")

**Interfaces:**
- Consumes: `Verificacao`, `EstadoDeVerificacao`, `DeducoesDoIRS`, `CalendarioDePrazos`.
- Produces:
  - **`RecuperaView`**
    - It lists the visible checks for the profile.
    - Each one has the state (Por ver / Feito / Não se aplica, chosen with a menu), the possible value, "Como verificar" (steps) and the sources.
    - At the top: "X verificações por ver · até Y €".
    - "Subscrições esquecidas" is a dynamic check. It uses `AnaliseDeRecorrentes`, which already exists, to list active recurring payments with no use marked; it is just a list with the monthly value, plus a link to Contas fixas.
  - **`IRSView`**
    - "Este ano" shows the deduction rows (`LinhaDeDeducao`) with a `BarraDeProgresso` against each ceiling and "Faltam X € para o teto".
    - Categories without `deducao` show a "Ligar categorias ao IRS" suggestion using `DeducoesDoIRS.sugestao`.
    - Then the IRS deadlines (`CalendarioDePrazos` filtered by `tema == .irs`), the IRS-theme guides (Task 12 format), the "Escolhas que poupam" section (guides) and the sources.

- [ ] **Step 1:** Implement.
- [ ] **Step 2:** Build. With test data, link "Saúde" to `.saude` and confirm the deduction row. Screenshot both screens.
- [ ] **Step 3:** Commit: "Recupera e IRS do ano".

### Task 12: Guias e temas de conteúdo (Trabalho, Casa, Poupar, Momentos, Contratos, Proteção)

**Files:**
- Create: `Lume/Interface/Descobrir/GuiaView.swift`
- Create: `Lume/Interface/Descobrir/TemaView.swift`
- Create: `Lume/Interface/Descobrir/TrabalhoView.swift`
- Create: `Lume/Interface/Descobrir/CasaView.swift`

**Interfaces:**
- Consumes: `Guia`, `SimuladorDeAtividade`, `SimuladorDeCasa`, `Conta`.
- Produces:
  - **`TemaView(tema:)`** is a generic screen. It shows, filtered by `tema`: guides, direitos, checks and deadlines. It is used for `poupar`, `momentos`, `contratos` and `protecao`.
  - **`GuiaView(guia:)`** shows sections, a checklist that can be ticked (state in `@AppStorage("guia-<id>")` as a JSON list of indices), `RodapeDeFontes` and `AvisoInformativo`.
  - **`TrabalhoView`** has three blocks.
    - "Simulador":
      - the inputs are annual billing, annual expenses and "primeiro ano";
      - it shows two side-by-side cards, "Recibos verdes" and "Sociedade", with net income, tax and reserve per month, plus the `pressupostos`;
      - it ends with the sentence "Em casos complexos, fala com um contabilista certificado."
    - "Guias" (`tema == .trabalho`).
    - "Gerir a atividade":
      - a picker "Conta da atividade" stored in `@AppStorage("contaDaAtividade")` (the `Conta.id`);
      - with an account chosen, it shows the account's income this year and "Põe de lado ~X €/mês", from `reservaMensal` with `primeiroAno` set by the user;
      - then the deadlines with `mostrarSe` for self-employed people.
  - `TemaView(tema: .contratos)` adds a "Fidelizações" list: name plus end date, stored in `@AppStorage("fidelizacoes")` as JSON. `NotificadorDePrazos` sends a notice 30 days before each end date, with the prefix `"fidelizacao-"`. The function is `static func agendarFidelizacoes(_ itens: [(nome: String, fim: Date)]) async`.
  - **`CasaView`** has:
    - "Prestação" (capital, rate, years → `prestacao`);
    - "IMT Jovem" (price, age from the profile, first home → exempt, not exempt, or "faltam parâmetros");
    - the guides (`tema == .casa`) and the direitos (`tema == .casa`).

- [ ] **Step 1:** Implement the views and connect the hub's cards to them.
- [ ] **Step 2:** Build and screenshot each theme.
- [ ] **Step 3:** Commit: "Guias, Trabalho e empresa, e Casa".

### Task 13: Planear → Dívidas

**Files:**
- Modify: `Lume/Interface/Orcamento/OrcamentoView.swift` (`Segmento.dividas = "Dívidas"`)
- Create: `Lume/Interface/Orcamento/DividasView.swift`
- Create: `Lume/Interface/Orcamento/NovaDividaView.swift`

**Interfaces:**
- Consumes: `Divida`, `PlanoDeDividas`.
- Produces:
  - **`DividasView`**, from top to bottom:
    - a total card with what you owe and what you pay per month, and "% do rendimento já comprometido" (the sum of payments ÷ the income in `DefinicoesDoMes` for the current month, if there is one);
    - a list of debts (tap → edit, long press → delete, the same pattern as Contas fixas);
    - a "Plano para sair" card with a snowball/avalanche selector, a `CampoDeEuros` for the monthly extra, and the result "Livre em <mês ano> · juros X €" (or "As prestações não cobrem os juros" if `nil`);
    - a fractional-payments alert if there are 2 or more `fracionado` items: "Tens N pagamentos fracionados ao mesmo tempo".
  - **`NovaDividaView`**: name, type, balance, rate (TAN %), payment, day and, for `fracionado`, the original price and the payments left. It shows `custoReal` right away.

- [ ] **Step 1:** Implement.
- [ ] **Step 2:** Build. Create 2 debts and check the plan. Screenshot.
- [ ] **Step 3:** Commit: "Planear: segmento Dívidas com plano para sair".

### Task 14: Explica-me isto

**Files:**
- Create: `Lume/Interpretacao/ExplicadorDeDocumentos.swift`
- Create: `Lume/Interface/Descobrir/ExplicaView.swift`
- Test: `LumeTests/ExplicadorDeDocumentosTests.swift`

**Interfaces:**
- Consumes: the Vision text recognition from `LeitorDeTalao` (reuse its recognition function; if it's private, extract `static func reconhecerTexto(em: CGImage) async throws -> String` into a shared helper in the same file), Foundation Models and `InterpretadorClaude` (for its key and request).
- Produces:
  - `struct Explicacao: Equatable { tipo: String; resumo: String; oQueFazer: [String]; prazo: String?; valor: Decimal? }`.
  - `@Generable struct ExplicacaoGerada`, with fields as strings and `@Guide` text in Portuguese.
  - `enum ExplicadorDeDocumentos`, with:
    - `static func validar(_ g: ExplicacaoGerada) -> Explicacao?`. It returns `nil` if `resumo` is empty, trims `oQueFazer` to at most 5 items, and reads `valor` with the same rules as the interpreters.
    - `static func explicarNoDispositivo(texto: String) async throws -> Explicacao`.
    - `static func explicarComClaude(texto: String, chave: String) async throws -> Explicacao`.
  - **`ExplicaView`**:
    - a "Fotografar" / "Escolher da galeria" button;
    - the recognised text, which can be expanded;
    - the explanation card;
    - "Usar o Claude para uma explicação melhor", only if there is a key;
    - "Nada sai do iPhone sem tu tocares em Usar o Claude.";
    - if Foundation Models isn't available, the message "A explicação precisa do Apple Intelligence ativo" and the recognised text.

- [ ] **Step 1: Write the failing tests:**
  - `validarRejeitaResumoVazio`;
  - `validarCortaPassos`: 8 items become 5;
  - `validarValor`: `"1 234,50"` becomes `1234.50`.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run the tests (PASS) and build. On the simulator, check the "sem Apple Intelligence" path with a gallery image.
- [ ] **Step 5:** Commit: "Explica-me isto: cartas e contratos explicados no iPhone".

---

## Phase 3: conteúdo do pacote PT (pesquisa e verificação)

### Task 15: Preencher `PT.json` com regras confirmadas em fontes oficiais

**Files:**
- Modify: `Lume/Recursos/Pacotes/PT.json`
- Create: `docs/pacotes/PT-fontes.md` (verification log: each rule, the official URL checked, the date, what was confirmed)
- Test: `LumeTests/PacotePTTests.swift`

**Content rules**
- A rule is `confirmada` **only** when an official page backs it up: `portaldasfinancas.gov.pt`, `info.portaldasfinancas.gov.pt`, `seg-social.pt`, `gov.pt`/ePortugal, `portaldahabitacao.pt`, `bportugal.pt`, `clientebancario.bportugal.pt`, `igcp.pt`, `dre.pt`/`diariodarepublica.pt`, `dges.gov.pt`, `iefp.pt`, `erse.pt`, `anacom.pt`, `consumidor.gov.pt`, `europa.eu`.
- Values found only in blogs go in as `porConfirmar` (hidden).
- `validaAte` = 31/12 of the year the rule applies to.
- `revistoEm` = the date of the check.

**Minimum coverage**
- **Questions (blocks):**
  - Tu: `dataDeNascimento`, `distrito`, `residenteEmPortugal`.
  - Trabalho: `situacao` (estudante / contaDeOutrem / contaPropria / desempregado / outro), `primeiroAnoDeAtividade`, `faturacaoAnualEscalao`.
  - Casa: `habitacao` (pais / arrendada / propria / creditoHabitacao), `contratoRegistado`, `primeiraHabitacao`.
  - Agregado: `estadoCivil`, `temDependentes`, `numeroDeDependentes`, `idadeDoDependenteMaisNovo`.
  - Rendimento: `rendimentoMensalEscalao`.
  - Especiais: `deficiencia60`, `trabalhadorEstudante`, `regressouDoEstrangeiro`, `investeEmCorretoraEstrangeira`, `temPPR`.
- **Direitos:** IRS Jovem, Porta 65 Jovem, Porta 65+, IMT/IS Jovem, garantia pública para habitação jovem, passe sub-23, abono de família, tarifa social de eletricidade, gás, água e internet, bolsa DGES, isenção de Segurança Social no primeiro ano de independente, Programa Regressar, dedução de PPR, estágios IEFP. Each one has its `quase` and `futuro` entries where it makes sense ("aos 35 perdes", "registando o contrato…").
- **Verificações:** IRS de anos anteriores (substituição, reclamação graciosa, revisão oficiosa), IRS Jovem não ativado, dependentes ou PPR esquecidos, faturas pendentes no e-Fatura, contas bancárias esquecidas (Base de Dados de Contas do BdP), certificados de aforro de familiares (IGCP), tarifas sociais, transferência do seguro de vida do crédito, voos atrasados ou cancelados (EU261, `europa.eu`), devolução em 14 dias de compras online, comissões bancárias e serviços mínimos bancários.
- **Prazos:** e-Fatura (fim de fevereiro), entrega do IRS (abril–junho), PPR até 31/12, declarações trimestrais da Segurança Social para independentes, IMI, IUC (com `mostrarSe`), Porta 65 (fases, se publicadas).
- **Parâmetros:** IAS, IRS brackets for the current year, deduction rates and ceilings (saúde, educação, rendas, gerais, IVA por fatura, PPR por idade), `atividade.coeficienteServicos`, `ss.independente.*`, `irc.*`, `imt.jovem.*`.
- **Guias:** at least 2 per content theme:
  - Trabalho: abrir atividade, ENI vs. Unipessoal, IVA.
  - Casa: arrendar, comprar.
  - Poupar: PPR, certificados, fundo de emergência.
  - Momentos: primeiro emprego, sair de casa, bebé, casar, herança, desemprego, emigrar ou regressar.
  - Contratos: fidelizações, energia (ERSE).
  - Proteção: burlas MB Way, phishing das Finanças.
  - IRS: escolhas que poupam, Anexo J, checklist do dia do IRS.

- [ ] **Step 1: Write the failing tests:**
  - `todasAsRegrasConfirmadasTemFonteOficial`: every `confirmada` rule has at least one `Fonte` whose `url.host` ends in one of the domains above.
  - `todasAsCondicoesUsamPerguntasExistentes`: every field referenced in conditions is a question `id` or a derived one (`idade`).
  - `parametrosUsadosExistem`: the keys read by `DeducoesDoIRS`, `SimuladorDeAtividade` and `SimuladorDeCasa` exist in `parametros` (or the corresponding rule is `porConfirmar` and the simulator shows "faltam parâmetros").
  - `perfilJovemArrendatario`: answers for a 27-year-old, employed, renting, with a registered contract and income in a middle bracket, give `temDireito` containing `irsJovem` and `porta65Jovem`.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Research each item on the official sites (fetch the pages), write it into `PT.json` and record it in `PT-fontes.md`.
- [ ] **Step 4:** Run all the tests. Expected: PASS.
- [ ] **Step 5:** Commit: "Pacote PT: direitos, verificações, prazos e guias com fontes oficiais".

### Task 16: Fecho

- [ ] **Step 1:** Run all the tests. Expected: `** TEST SUCCEEDED **`.
- [ ] **Step 2:** Screenshot every new screen (light and dark) with test data. Show them to the author.
- [ ] **Step 3:** Update the `README.md` (new features and sections) and the screenshots in `docs/screenshots/`.
- [ ] **Step 4:** Commit: "README: Descobrir, direitos, IRS, empresa e dívidas".

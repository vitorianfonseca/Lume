# Lançar a Lume na App Store

O caminho do código até à App Store, por ordem. Marca cada passo à medida que o fazes.

> [!IMPORTANT]
> Três coisas têm de estar trocadas antes de submeter. Procura-as com:
> ```sh
> grep -rn "NOME_DO_RESPONSAVEL\|EMAIL_DE_SUPORTE" docs site Lume
> ```
> - `NOME_DO_RESPONSAVEL` — o teu nome legal (o mesmo da conta de programador).
> - `EMAIL_DE_SUPORTE` — um email teu só para a Lume (por exemplo, um Gmail novo).
> - Depois de trocar nos `.md`, corre `python3 -I site/gerar.py` para atualizar o site.

## 1. Conta e identidade

- [ ] **Apple Developer Program** (99 €/ano) em [developer.apple.com/programs](https://developer.apple.com/programs/). Como pessoa singular, o teu nome aparece na App Store como vendedor.
- [ ] **Acordos, impostos e banco** em App Store Connect → Negócio. Sem o acordo de "Apps pagas" assinado e o IBAN preenchido, as subscrições não aparecem.
- [ ] Email de suporte criado e a funcionar.

## 2. Site (privacidade, termos, suporte)

A App Store exige uma URL pública de privacidade e de suporte. O repositório da Lume é privado, por isso o site vai num repositório público à parte:

```sh
# 1. Cria no GitHub um repositório PÚBLICO chamado lume-site (vazio).
# 2. Publica a pasta site/ nele:
cd site
git init -b main
git add index.html suporte.html privacidade.html termos.html estilo.css *.png capturas
git commit -m "Site da Lume"
git remote add origin https://github.com/vitorianfonseca/lume-site.git
git push -u origin main
# 3. No GitHub: lume-site → Settings → Pages → Branch: main / root → Save.
```

- [ ] Abre `https://vitorianfonseca.github.io/lume-site/privacidade.html` e confirma que carrega.
- [ ] Se escolheres outro endereço (domínio próprio, Netlify…), troca-o em `Lume/Dados/LigacoesDaLume.swift` e em `docs/app-store/metadados.md`.

## 3. App Store Connect

- [ ] **Criar a app:** Apps → + → Nova app. Plataforma iOS, nome "Lume: Gastos, IRS e Apoios", língua principal Português (Portugal), ID do pacote `com.vitoriafonseca.lume`, SKU `LUME-IOS-001`.
- [ ] **Subscrições:** Funcionalidades → Subscrições → grupo "Lume Plus" com os dois produtos de [`app-store/metadados.md`](app-store/metadados.md#compras-na-app). Os IDs têm de ser exatamente os do código. Cada produto precisa de uma captura do ecrã de assinatura para revisão: corre a app pelo Xcode (⌘R, que usa o `Lume.storekit`) e fotografa Perfil → Lume Plus com os preços à vista.
- [ ] **Textos:** copia de [`app-store/metadados.md`](app-store/metadados.md) (pt-PT e en-US).
- [ ] **Privacidade da app, classificação etária e encriptação:** responde com [`app-store/questionarios.md`](app-store/questionarios.md).
- [ ] **Screenshots:** carrega os 6 de `docs/app-store/capturas/pt-PT` e de `en-US` (já em 6,9").
- [ ] **Ícone:** vem da build (`AppIcon` no catálogo); não é preciso carregar à parte.

## 4. A build

- [ ] No Xcode: alvo Lume → Signing & Capabilities → equipa certa e "Automatically manage signing".
- [ ] Confirma as capacidades no portal: iCloud (CloudKit, contentor `iCloud.com.vitoriafonseca.lume`), Push Notifications, App Groups (`group.com.vitoriafonseca.lume`) e **Sign in with Apple** (o Xcode ativa-a ao assinar, porque já está no `Lume.entitlements`).
- [ ] **CloudKit em produção:** em [icloud.developer.apple.com](https://icloud.developer.apple.com) → o contentor → *Deploy Schema Changes* para Production. Sem isto, a sincronização falha nas builds da App Store.
- [ ] Versão `1.0`, build `1` (sobe a build em cada envio).
- [ ] Product → Archive → Distribute App → App Store Connect → Upload.
- [ ] Sem avisos de "Missing Purpose String" (câmara, microfone, fala e Face ID já têm texto em pt-PT e en).

## 5. TestFlight

- [ ] Testes internos contigo, no teu iPhone, com a build da App Store: registar por texto, voz e talão; comprar o Plus com uma conta Sandbox; restaurar; iCloud entre dois aparelhos; exportar e importar `.lume`; Face ID.
- [ ] Testes externos com 5–10 pessoas durante 1–2 semanas (a primeira build externa passa por uma revisão curta).
- [ ] Corrige o que aparecer e envia uma build nova.

## 6. Submeter

- [ ] Escolhe a build, cola as notas de revisão de `questionarios.md`, marca "Lançar manualmente" para escolheres o dia.
- [ ] A revisão costuma demorar 1–3 dias. Se for rejeitada, lê a mensagem com calma: responde no Resolution Center ou corrige e reenvia.

## 7. Depois de aprovada

- [ ] Troca o "Em breve na App Store" de `site/index.html` pelo link da app.
- [ ] Revê o conteúdo do Descobrir (`PacotePT.json`) a cada mudança de lei e, no mínimo, em janeiro (novo ano fiscal) e em abril (IRS).
- [ ] Responde a todas as avaliações nas primeiras semanas.

## O que ainda falta no produto

| | O quê | Estado |
|---|---|---|
| 🟠 | **Pôr o servidor da Lumi no ar** | O código e os testes estão feitos (`servidor/lumi`). Falta só deployar (≈10 min, passos em [`servidor/lumi/README.md`](../servidor/lumi/README.md)), pôr o endereço em `LigacoesDaLume.servidorDaLumi` e **trocar os textos legais** com [`legal/ao-ligar-o-servidor.md`](legal/ao-ligar-o-servidor.md). Sem isto, quem paga o Plus e não tem Apple Intelligence continua sem a Lumi a não ser que ponha uma chave da Anthropic. |

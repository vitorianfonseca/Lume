# Questionários do App Store Connect

As respostas para cada questionário que a Apple pede antes de publicar, com o porquê de cada uma. Foram tiradas do código: se o código mudar (por exemplo, um servidor para a Lumi), revê esta página.

## 1. Privacidade da app ("etiqueta nutricional")

**App Store Connect → A tua app → Privacidade da app**

> **Recolhes dados desta app?** → **Sim**, só por causa da IA opcional da Anthropic. Sem ela, a resposta seria "Não".

A Apple considera "recolha" enviar dados para fora do aparelho de forma a que tu ou um parceiro os possa guardar para lá do pedido. A Lume não tem servidor, mas quando a pessoa escolhe o Claude e põe a sua chave, a app envia texto à Anthropic, que pode guardá-lo por um período limitado. A forma prudente é declarar isso:

| Tipo de dados | Recolhido? | Associado à pessoa? | Rastreio? | Finalidade |
|---|---|---|---|---|
| Informações financeiras → Outras informações financeiras | Sim | Não | Não | Funcionalidade da app |
| Conteúdo do utilizador → Outro conteúdo do utilizador | Sim | Não | Não | Funcionalidade da app |

**Iniciar sessão com a Apple** não muda esta etiqueta: o nome, o email e o identificador ficam no iPhone e nunca são enviados para ti nem para terceiros, por isso não contam como recolha.

Tudo o resto → **Não recolhido**: contactos, localização, identificadores, dados de utilização, diagnósticos, compras (as compras são da Apple), saúde, pesquisa, navegação, áudio (a voz é reconhecida pela Apple).

**Porquê "não associado":** a Lume não tem contas, nomes nem identificadores; o pedido vai com a chave da própria pessoa, sem nada que a Lume possa ligar a ela.

**Rastreio:** Não. Não há SDKs de publicidade nem de analytics. O `PrivacyInfo.xcprivacy` já diz `NSPrivacyTracking = false`.

> Se a Lumi passar a usar um servidor teu (sem chave da pessoa), a resposta continua "Sim", mas o servidor tem de aparecer na política de privacidade.

## 2. Classificação etária

**App Store Connect → Informações da app → Classificação etária**

| Pergunta | Resposta |
|---|---|
| Violência, sexo, nudez, linguagem, drogas, terror | Nenhum |
| Jogos de azar simulados / concursos | Não |
| Acesso sem restrições à web | Não |
| Conteúdo gerado por utilizadores / interação entre utilizadores | Não |
| Mensagens ou chat com outras pessoas | Não |
| Conteúdo gerado por IA / assistente | Sim — a Lumi responde a perguntas sobre as finanças da pessoa, só a partir dos dados dela |
| Temas médicos ou de bem-estar | Não |
| Publicidade | Não |
| Controlos parentais / verificação de idade | Não |

**Resultado esperado:** 4+ (ou 9+, se a Apple puxar a classificação por causa da IA). Ambos servem.

## 3. Conformidade de exportação (encriptação)

**Ao submeter uma build → "A tua app usa encriptação?"**

- Usa encriptação? **Sim** — HTTPS para a API da Anthropic e a encriptação do sistema (Keychain, proteção de ficheiros).
- Está isenta? **Sim** — só usa a encriptação do sistema operativo e HTTPS, sem algoritmos próprios.

Para não teres de responder em cada build, junta ao `Info.plist` (já preparado no projeto):

```xml
<key>ITSAppUsesNonExemptEncryption</key>
<false/>
```

## 4. Direitos de conteúdo

- **A app contém, mostra ou acede a conteúdo de terceiros?** → **Sim**: o Descobrir resume regras e prazos publicados por entidades públicas portuguesas (Portal das Finanças, Segurança Social, Diário da República…), sempre com ligação à fonte. A legislação e a informação pública não têm restrições de reutilização. Se a Apple perguntar, responde que são factos públicos citados com fonte.

## 5. Notas para a revisão da Apple

**Ao submeter → Informações para revisão da app → Notas.** Cola isto (em inglês, que é o que a equipa de revisão lê):

```
Thank you for reviewing Lume.

NO ACCOUNT NEEDED. Lume has no accounts of its own and no server. "Continue with Apple" on the welcome screen (and in Profile → Name and photo) is optional and only fills in the user's name; tapping "Começar" / "Get started" skips it. All data stays on the device and in the user's private iCloud database.

GETTING STARTED. Open the app and follow the short welcome. To see the app with data, set a monthly income when asked (e.g. 1500) and log a few expenses on the Register tab by typing, for example: "coffee 1.20", "lunch 12.50", "uber 8".

LUME PLUS (in-app subscription). Go to Profile (last tab) → Lume Plus to see the paywall with both plans. Locked Plus features also show an "Unlock with Plus" button. Use a Sandbox account to purchase. After subscribing, the Plus features unlock: the full Lumi assistant (floating gold mascot, bottom right), "Explain this" (Discover → Explain this), work and housing simulators (Discover → Work / Housing), the debt plan (Plan → Debts) and extra themes (Profile → Theme).

AI FEATURES. Lumi and "Explain this" use Apple Intelligence on device when available. Optionally, the user can paste their own Anthropic API key in Profile → Intelligence to use Claude instead; this is never required, and no key is bundled with the app.

DISCOVER. The Discover tab shows Portuguese public benefits and tax rules, each with a link to the official source. It is information, not financial advice, as stated in the app.

APPLE PAY AUTOMATION. Profile → Automatic logging explains how to create a Shortcuts automation that logs Apple Pay payments; it is optional.

Contact: EMAIL_DE_SUPORTE
```

**Conta de demonstração:** não é precisa (desliga "É necessário iniciar sessão").

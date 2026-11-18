# Textos a trocar quando ligares o servidor da Lumi

Hoje os textos legais dizem que **a Lume não tem servidor** e que "nós não
vemos nem guardamos nada". Isso é verdade enquanto `servidorDaLumi` (em
`Lume/Dados/LigacoesDaLume.swift`) for `nil`. **No dia em que o puseres no ar,
troca estes textos antes de submeter a build**, senão a política de privacidade
fica errada.

## O que muda de facto

Quem tem o Lume Plus e não pôs chave própria passa a enviar o mesmo conteúdo
(frases, perguntas à Lumi com o resumo calculado pela app, texto de documentos,
descrição e preço de produtos) ao **servidor da Lumi**, que o reencaminha para a
Anthropic. O servidor só guarda um contador de pedidos por dia por assinatura
(o identificador da transação original da Apple) para aplicar o limite. Não
guarda o conteúdo dos pedidos nem das respostas. Quem usa a chave própria
continua a falar direto com a Anthropic.

## `docs/legal/privacidade.md` — secção 3a (pt)

> **a) Inteligência artificial da Anthropic (opcional).** Por omissão, a interpretação de texto usa o modelo da Apple, no próprio iPhone. Se usares o Claude, da Anthropic, o pedido segue de duas formas: com a **tua chave** (Perfil → Inteligência), vai diretamente para a API da Anthropic; com o **Lume Plus** e sem chave, passa pelo servidor da Lume, que confirma a tua assinatura e o reencaminha para a Anthropic. Em ambos os casos, só quando usas a função, vai: [manter a lista atual]. O servidor da Lume não guarda o conteúdo dos pedidos nem das respostas; guarda apenas um contador diário de pedidos, ligado ao identificador da tua assinatura, para limitar abusos. Os pedidos ficam sujeitos à política de privacidade da Anthropic.

(Fazer o equivalente na versão em inglês, secção 3a.)

## `docs/legal/termos.md` — Lume Plus (pt e en)

Trocar "Algumas funções de inteligência artificial podem exigir uma chave própria
da Anthropic" por: "As funções de inteligência artificial estão incluídas no
Lume Plus, com um limite diário de uso razoável. Sem o Plus, podes usar a tua
própria chave da Anthropic, segundo os termos dela."

## `docs/app-store/questionarios.md`

- Recolha de dados: continua **Sim**. Acrescenta que o conteúdo passa pelo
  servidor da Lume (sem ser guardado) e que o identificador da compra é usado
  para limitar o uso. Tipo de dados a declarar: "Identificadores → ID do
  utilizador" (ligado à pessoa, finalidade: funcionalidade da app).
- Notas de revisão: troca "no key is bundled with the app" por "Lume Plus
  subscribers use Claude through the Lume server, which verifies the App Store
  subscription; no API key is bundled with the app. Users can instead paste
  their own key."

Depois de trocar os `.md`: `python3 -I site/gerar.py` para atualizar o site.

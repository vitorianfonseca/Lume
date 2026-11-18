# Servidor da Lumi

Um Cloudflare Worker pequeno (cerca de 150 linhas, sem dependências) que deixa
quem tem o **Lume Plus** usar a Lumi e o "Explica-me isto" **sem chave da
Anthropic**. A app envia o mesmo pedido que enviaria à API, com a transação da
assinatura (assinada pela Apple) no cabeçalho `Authorization`. O servidor:

1. verifica a assinatura e a cadeia de certificados até à Apple Root CA - G3;
2. confirma bundle, produto, validade e que não foi reembolsada;
3. limita o uso (150 pedidos por assinante por dia) e os pedidos (só os modelos
   e ferramentas que a app usa, `max_tokens` até 4096, sem streaming);
4. reencaminha para a Anthropic com a chave guardada no servidor.

A chave da Anthropic nunca sai do servidor nem passa pela app.

## Pôr no ar (uma vez, ~10 minutos)

Precisas de uma conta gratuita na Cloudflare e de uma chave da Anthropic.

```sh
cd servidor/lumi
npm install
npx wrangler login
npx wrangler kv namespace create USO        # copia o id para o wrangler.toml
# em wrangler.toml: PRODUTOS = "com.vitoriafonseca.lume.plus.mensal,com.vitoriafonseca.lume.plus.anual"
npx wrangler secret put ANTHROPIC_API_KEY   # cola a chave
npm run deploy                              # devolve o endereço https://lume-lumi.<conta>.workers.dev
```

Depois, em `Lume/Dados/LigacoesDaLume.swift`, troca `servidorDaLumi` pelo
endereço devolvido (sem barra no fim) e faz uma build nova.

## Testar

```sh
npm test    # 15 testes, com uma cadeia de certificados de teste
curl https://lume-lumi.<conta>.workers.dev/saude
```

Na app, com uma conta Sandbox que tenha o Plus e **sem** chave própria,
experimenta a Lumi: tem de responder. Sem Plus, o servidor responde 403.

## Custo e segurança

- Define um limite de gasto mensal na consola da Anthropic: é a rede de
  segurança contra abuso.
- O limite diário (`LIMITE_DIARIO`) conta por assinatura, não por aparelho.
- Quem usar a sua própria chave continua a falar direto com a Anthropic.

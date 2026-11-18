import test from "node:test";
import assert from "node:assert/strict";
import servidor, { pedidoPermitido, assinaturaAtiva } from "../src/index.js";
import { verificarTransacao, ErroDeAssinatura, RAIZ_APPLE_G3_SHA256 } from "../src/apple.js";
import { criarCadeia, assinar, ENV, transacaoAtiva, kvDeMemoria } from "./ajudantes.js";

const cadeia = criarCadeia();
const verificacao = { raizSha256: cadeia.raizSha256 };
const corpoBom = { model: "claude-opus-5", max_tokens: 512, messages: [{ role: "user", content: "olá" }] };

function chamar(jws, corpo = corpoBom, { kv = kvDeMemoria(), env = {}, buscar } = {}) {
  const pedido = new Request("https://lumi.exemplo/v1/messages", {
    method: "POST",
    headers: jws ? { authorization: `Bearer ${jws}` } : {},
    body: JSON.stringify(corpo),
  });
  const visto = [];
  const falso = buscar ?? (async (url, init) => { visto.push({ url, init }); return new Response('{"ok":1}', { status: 200 }); });
  return servidor.fetch(pedido, { ...ENV, USO: kv, ...env }, {}, { verificacao, buscar: falso }).then((r) => ({ r, visto }));
}

test("a raiz fixada é a Apple Root CA - G3", () => {
  assert.equal(RAIZ_APPLE_G3_SHA256, "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179");
});

test("uma transação bem assinada passa", async () => {
  const t = await verificarTransacao(assinar(cadeia, transacaoAtiva()), Date.now(), verificacao);
  assert.equal(t.originalTransactionId, "1000");
});

test("a raiz real da Apple rejeita uma cadeia de teste", async () => {
  await assert.rejects(verificarTransacao(assinar(cadeia, transacaoAtiva())), ErroDeAssinatura);
});

test("conteúdo alterado depois de assinar é rejeitado", async () => {
  const jws = assinar(cadeia, transacaoAtiva());
  const [c, , s] = jws.split(".");
  const falso = Buffer.from(JSON.stringify(transacaoAtiva({ expiresDate: Date.now() + 9e12 }))).toString("base64url");
  await assert.rejects(verificarTransacao(`${c}.${falso}.${s}`, Date.now(), verificacao), ErroDeAssinatura);
});

test("assinada por outra chave é rejeitada", async () => {
  const outra = criarCadeia();
  const jws = assinar({ ...outra, x5c: cadeia.x5c }, transacaoAtiva());
  await assert.rejects(verificarTransacao(jws, Date.now(), verificacao), ErroDeAssinatura);
});

test("cadeia sem as extensões da Apple é rejeitada", async () => {
  const semOids = criarCadeia({ oids: false });
  const jws = assinar(semOids, transacaoAtiva());
  await assert.rejects(verificarTransacao(jws, Date.now(), { raizSha256: semOids.raizSha256 }), ErroDeAssinatura);
});

test("certificado fora da validade é rejeitado", async () => {
  const jws = assinar(cadeia, transacaoAtiva());
  await assert.rejects(verificarTransacao(jws, Date.now() + 400 * 86_400_000, verificacao), ErroDeAssinatura);
});

test("lixo e algoritmo errado são rejeitados", async () => {
  await assert.rejects(verificarTransacao("abc"), ErroDeAssinatura);
  await assert.rejects(verificarTransacao(assinar(cadeia, transacaoAtiva(), { alg: "none" }), Date.now(), verificacao), ErroDeAssinatura);
});

test("assinaturaAtiva: bundle, produto, expiração e revogação", () => {
  assert.ok(assinaturaAtiva(transacaoAtiva(), ENV));
  assert.ok(!assinaturaAtiva(transacaoAtiva({ bundleId: "outra.app" }), ENV));
  assert.ok(!assinaturaAtiva(transacaoAtiva({ productId: "outro" }), ENV));
  assert.ok(!assinaturaAtiva(transacaoAtiva({ expiresDate: Date.now() - 1 }), ENV));
  assert.ok(!assinaturaAtiva(transacaoAtiva({ revocationDate: Date.now() }), ENV));
  assert.ok(!assinaturaAtiva(transacaoAtiva({ environment: "Xcode" }), ENV));
});

test("pedidoPermitido", () => {
  assert.equal(pedidoPermitido(corpoBom), null);
  assert.ok(pedidoPermitido({ ...corpoBom, model: "claude-caro" }));
  assert.ok(pedidoPermitido({ ...corpoBom, max_tokens: 100000 }));
  assert.ok(pedidoPermitido({ ...corpoBom, stream: true }));
  assert.ok(pedidoPermitido({ ...corpoBom, tools: [{ type: "bash_20250124" }] }));
  assert.equal(pedidoPermitido({ ...corpoBom, tools: [{ type: "web_search_20260209", name: "web_search" }] }), null);
});

test("sem assinatura: 401; assinatura inválida: 401", async () => {
  assert.equal((await chamar(null)).r.status, 401);
  assert.equal((await chamar("lixo.lixo.lixo")).r.status, 401);
});

test("assinatura expirada: 403 e nada é reencaminhado", async () => {
  const { r, visto } = await chamar(assinar(cadeia, transacaoAtiva({ expiresDate: Date.now() - 1000 })));
  assert.equal(r.status, 403);
  assert.equal(visto.length, 0);
});

test("pedido válido é reencaminhado com a chave do servidor, sem expor a do cliente", async () => {
  const { r, visto } = await chamar(assinar(cadeia, transacaoAtiva()));
  assert.equal(r.status, 200);
  assert.equal(visto.length, 1);
  assert.equal(visto[0].url, "https://api.anthropic.com/v1/messages");
  assert.equal(visto[0].init.headers["x-api-key"], "sk-ant-segredo");
  assert.equal(visto[0].init.headers.authorization, undefined);
});

test("modelo ou max_tokens fora dos limites: 400", async () => {
  const jws = assinar(cadeia, transacaoAtiva());
  assert.equal((await chamar(jws, { ...corpoBom, model: "claude-caro" })).r.status, 400);
  assert.equal((await chamar(jws, { ...corpoBom, max_tokens: 99999 })).r.status, 400);
});

test("limite diário por assinante: o 4.º pedido de 3 dá 429; outro assinante não é afetado", async () => {
  const kv = kvDeMemoria();
  const a = assinar(cadeia, transacaoAtiva());
  for (let i = 0; i < 3; i++) assert.equal((await chamar(a, corpoBom, { kv })).r.status, 200);
  assert.equal((await chamar(a, corpoBom, { kv })).r.status, 429);
  const b = assinar(cadeia, transacaoAtiva({ originalTransactionId: "2000" }));
  assert.equal((await chamar(b, corpoBom, { kv })).r.status, 200);
});

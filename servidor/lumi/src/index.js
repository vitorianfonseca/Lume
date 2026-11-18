// Servidor da Lumi: deixa quem tem o Lume Plus usar o Claude sem chave
// própria. Recebe o mesmo pedido que iria para a API da Anthropic, confirma
// que a assinatura do Plus é real e está ativa (transação assinada pela Apple),
// limita o uso e reencaminha com a chave guardada aqui. A app nunca vê a chave.
import { verificarTransacao, ErroDeAssinatura } from "./apple.js";

const MODELOS = ["claude-opus-5", "claude-opus-5-5"];
const MAX_TOKENS = 4096;
const MAX_CORPO = 200_000; // bytes
const FERRAMENTAS_OK = /^web_search_\d+$/;

const json = (corpo, status = 200) =>
  new Response(JSON.stringify(corpo), { status, headers: { "content-type": "application/json" } });

/** Valida o pedido e devolve um erro (texto) ou null. */
export function pedidoPermitido(corpo) {
  if (!corpo || typeof corpo !== "object") return "corpo inválido";
  if (!MODELOS.includes(corpo.model)) return "modelo não permitido";
  if (!Number.isInteger(corpo.max_tokens) || corpo.max_tokens < 1 || corpo.max_tokens > MAX_TOKENS) return "max_tokens fora do limite";
  if (corpo.stream) return "stream não suportado";
  if (corpo.tools !== undefined) {
    if (!Array.isArray(corpo.tools) || corpo.tools.some((t) => !FERRAMENTAS_OK.test(String(t?.type)))) return "ferramenta não permitida";
  }
  return null;
}

export function assinaturaAtiva(t, env, agora = Date.now()) {
  const produtos = String(env.PRODUTOS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  return (
    t.bundleId === env.BUNDLE_ID &&
    produtos.includes(t.productId) &&
    !t.revocationDate &&
    Number(t.expiresDate) > agora &&
    ["Production", "Sandbox"].includes(t.environment)
  );
}

export default {
  async fetch(pedido, env, _ctx, opcoes = {}) {
    const url = new URL(pedido.url);
    if (url.pathname === "/saude") return json({ ok: true });
    if (pedido.method !== "POST" || url.pathname !== "/v1/messages") return json({ erro: "não encontrado" }, 404);

    const auth = pedido.headers.get("authorization") ?? "";
    if (!auth.startsWith("Bearer ")) return json({ erro: "sem assinatura" }, 401);

    let transacao;
    try {
      transacao = await verificarTransacao(auth.slice(7), Date.now(), opcoes.verificacao);
    } catch (e) {
      if (e instanceof ErroDeAssinatura) return json({ erro: "assinatura inválida" }, 401);
      throw e;
    }
    if (!assinaturaAtiva(transacao, env)) return json({ erro: "o Lume Plus não está ativo" }, 403);

    const texto = await pedido.text();
    if (texto.length > MAX_CORPO) return json({ erro: "pedido grande demais" }, 413);
    let corpo;
    try { corpo = JSON.parse(texto); } catch { return json({ erro: "JSON inválido" }, 400); }
    const problema = pedidoPermitido(corpo);
    if (problema) return json({ erro: problema }, 400);

    // Um contador por assinante e por dia (a identidade é a transação original, que não muda nas renovações).
    const limite = Number(env.LIMITE_DIARIO ?? 150);
    const dia = new Date().toISOString().slice(0, 10);
    const chaveDeUso = `uso:${transacao.originalTransactionId}:${dia}`;
    const usados = Number((await env.USO.get(chaveDeUso)) ?? 0);
    if (usados >= limite) return json({ erro: "limite diário atingido" }, 429);
    await env.USO.put(chaveDeUso, String(usados + 1), { expirationTtl: 172800 });

    const cabecalhos = {
      "content-type": "application/json",
      "x-api-key": env.ANTHROPIC_API_KEY,
      "anthropic-version": pedido.headers.get("anthropic-version") ?? "2023-06-01",
    };
    const beta = pedido.headers.get("anthropic-beta");
    if (beta && /^[a-z0-9,\-]{1,100}$/.test(beta)) cabecalhos["anthropic-beta"] = beta;

    const resposta = await (opcoes.buscar ?? fetch)("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: cabecalhos,
      body: JSON.stringify(corpo),
    });
    return new Response(resposta.body, { status: resposta.status, headers: { "content-type": "application/json" } });
  },
};

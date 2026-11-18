// Verifica uma transação assinada da App Store (JWS do StoreKit 2) sem
// bibliotecas: só Web Crypto. A cadeia x5c tem de acabar na Apple Root CA - G3
// (fixada pelo SHA-256 do certificado) e a folha tem de ter a extensão que a
// Apple põe nos certificados de assinatura de recibos.

export const RAIZ_APPLE_G3_SHA256 =
  "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179";

const OID_FOLHA = [0x2a, 0x86, 0x48, 0x86, 0xf7, 0x63, 0x64, 0x06, 0x0b, 0x01]; // 1.2.840.113635.100.6.11.1
const OID_INTERMEDIO = [0x2a, 0x86, 0x48, 0x86, 0xf7, 0x63, 0x64, 0x06, 0x02, 0x01]; // 1.2.840.113635.100.6.2.1

// ---------- DER mínimo ----------
function lerTlv(b, pos) {
  const tag = b[pos];
  let len = b[pos + 1];
  let inicio = pos + 2;
  if (len & 0x80) {
    const n = len & 0x7f;
    len = 0;
    for (let i = 0; i < n; i++) len = len * 256 + b[pos + 2 + i];
    inicio = pos + 2 + n;
  }
  return { tag, inicio, fim: inicio + len, tudoFim: inicio + len, ini: pos };
}
function filhos(b, tlv) {
  const r = [];
  let p = tlv.inicio;
  while (p < tlv.fim) {
    const t = lerTlv(b, p);
    r.push(t);
    p = t.fim;
  }
  return r;
}
const bytes = (b, t) => b.subarray(t.ini, t.fim);

function lerCertificado(der) {
  const raiz = lerTlv(der, 0);
  const [tbs, algAssinatura, assinatura] = filhos(der, raiz);
  const campos = filhos(der, tbs);
  let i = campos[0].tag === 0xa0 ? 1 : 0; // versão opcional
  const validade = filhos(der, campos[i + 3]);
  const spki = campos[i + 5];
  const algSpki = filhos(der, spki)[0];
  const oidCurva = filhos(der, algSpki)[1];
  const curva = Array.from(der.subarray(oidCurva.inicio, oidCurva.fim)).join(",");
  const CURVAS = { "42,134,72,206,61,3,1,7": "P-256", "43,129,4,0,34": "P-384" };
  const oidAlg = filhos(der, algAssinatura)[0];
  const alg = Array.from(der.subarray(oidAlg.inicio, oidAlg.fim)).join(",");
  const HASHES = { "42,134,72,206,61,4,3,2": "SHA-256", "42,134,72,206,61,4,3,3": "SHA-384" };
  return {
    der,
    tbs: bytes(der, tbs),
    spki: bytes(der, spki),
    curva: CURVAS[curva],
    hash: HASHES[alg],
    assinatura: der.subarray(assinatura.inicio + 1, assinatura.fim), // sem o byte dos bits por usar
    naoAntes: dataAsn1(der, validade[0]),
    naoDepois: dataAsn1(der, validade[1]),
  };
}

function dataAsn1(der, t) {
  const s = new TextDecoder().decode(der.subarray(t.inicio, t.fim));
  if (t.tag === 0x17) {
    const ano = Number(s.slice(0, 2));
    return Date.UTC(ano >= 50 ? 1900 + ano : 2000 + ano, +s.slice(2, 4) - 1, +s.slice(4, 6), +s.slice(6, 8), +s.slice(8, 10), +s.slice(10, 12));
  }
  return Date.UTC(+s.slice(0, 4), +s.slice(4, 6) - 1, +s.slice(6, 8), +s.slice(8, 10), +s.slice(10, 12), +s.slice(12, 14));
}

// ECDSA em DER (SEQ{r,s}) -> r||s, o formato do Web Crypto.
function ecdsaParaCru(der, tamanho) {
  const seq = lerTlv(der, 0);
  const saida = new Uint8Array(tamanho * 2);
  filhos(der, seq).forEach((t, k) => {
    let v = der.subarray(t.inicio, t.fim);
    while (v.length > tamanho && v[0] === 0) v = v.subarray(1);
    saida.set(v, k * tamanho + (tamanho - v.length));
  });
  return saida;
}

async function assinadoPor(cert, emissor) {
  if (!cert.hash || !emissor.curva) return false;
  const chave = await crypto.subtle.importKey("spki", emissor.spki, { name: "ECDSA", namedCurve: emissor.curva }, false, ["verify"]);
  const tam = emissor.curva === "P-256" ? 32 : 48;
  return crypto.subtle.verify({ name: "ECDSA", hash: cert.hash }, chave, ecdsaParaCru(cert.assinatura, tam), cert.tbs);
}

const contem = (b, padrao) => {
  for (let i = 0; i + padrao.length <= b.length; i++) {
    let ok = true;
    for (let j = 0; j < padrao.length; j++) if (b[i + j] !== padrao[j]) { ok = false; break; }
    if (ok) return true;
  }
  return false;
};

const deBase64 = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
const deBase64Url = (s) => deBase64(s.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(s.length / 4) * 4, "="));
const hex = (buf) => Array.from(new Uint8Array(buf), (x) => x.toString(16).padStart(2, "0")).join("");

export class ErroDeAssinatura extends Error {}

/**
 * Devolve o conteúdo da transação se a assinatura e a cadeia forem válidas.
 * `opcoes.raizSha256` e `opcoes.exigirOidsDaApple` existem para os testes.
 */
export async function verificarTransacao(jws, agora = Date.now(), opcoes = {}) {
  const raizEsperada = opcoes.raizSha256 ?? RAIZ_APPLE_G3_SHA256;
  const exigirOids = opcoes.exigirOidsDaApple ?? true;
  const partes = String(jws).split(".");
  if (partes.length !== 3) throw new ErroDeAssinatura("formato");
  let cabecalho, conteudo;
  try {
    cabecalho = JSON.parse(new TextDecoder().decode(deBase64Url(partes[0])));
    conteudo = JSON.parse(new TextDecoder().decode(deBase64Url(partes[1])));
  } catch {
    throw new ErroDeAssinatura("formato");
  }
  if (cabecalho.alg !== "ES256" || !Array.isArray(cabecalho.x5c) || cabecalho.x5c.length < 2 || cabecalho.x5c.length > 4) {
    throw new ErroDeAssinatura("cabeçalho");
  }
  const certs = cabecalho.x5c.map((c) => lerCertificado(deBase64(c)));
  // A última tem de ser a raiz da Apple (fixada); se vier só folha+intermédio, completa-se com ela? Não: a Apple envia as 3.
  const raiz = certs[certs.length - 1];
  const impressao = hex(await crypto.subtle.digest("SHA-256", raiz.der));
  if (impressao !== raizEsperada) throw new ErroDeAssinatura("raiz");
  for (let i = 0; i < certs.length - 1; i++) {
    if (!(await assinadoPor(certs[i], certs[i + 1]))) throw new ErroDeAssinatura("cadeia");
  }
  for (const c of certs) if (agora < c.naoAntes || agora > c.naoDepois) throw new ErroDeAssinatura("certificado fora da validade");
  if (exigirOids) {
    if (!contem(certs[0].der, OID_FOLHA)) throw new ErroDeAssinatura("folha sem extensão da Apple");
    if (!contem(certs[1].der, OID_INTERMEDIO)) throw new ErroDeAssinatura("intermédio sem extensão da Apple");
  }
  // A assinatura do JWS é da folha (já em r||s).
  const chaveFolha = await crypto.subtle.importKey("spki", certs[0].spki, { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"]);
  const valida = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    chaveFolha,
    deBase64Url(partes[2]),
    new TextEncoder().encode(partes[0] + "." + partes[1]),
  );
  if (!valida) throw new ErroDeAssinatura("assinatura");
  return conteudo;
}

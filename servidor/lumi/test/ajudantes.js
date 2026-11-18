// Cria uma cadeia de certificados de teste (raiz P-384, intermédio P-384,
// folha P-256) com as extensões da Apple e assina transações com ela.
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { createHash, createPrivateKey, sign } from "node:crypto";
import { tmpdir } from "node:os";
import { join } from "node:path";

const sh = (cwd, ...args) => execFileSync("openssl", args, { cwd, stdio: "pipe" });

export function criarCadeia({ diasFolha = 30, oids = true } = {}) {
  const d = mkdtempSync(join(tmpdir(), "lume-cadeia-"));
  writeFileSync(join(d, "folha.ext"), "basicConstraints=CA:FALSE\n" + (oids ? "1.2.840.113635.100.6.11.1=ASN1:NULL\n" : ""));
  writeFileSync(join(d, "inter.ext"), "basicConstraints=critical,CA:TRUE\n" + (oids ? "1.2.840.113635.100.6.2.1=ASN1:NULL\n" : ""));
  writeFileSync(join(d, "raiz.ext"), "basicConstraints=critical,CA:TRUE\n");
  sh(d, "ecparam", "-name", "secp384r1", "-genkey", "-noout", "-out", "raiz.key");
  sh(d, "req", "-new", "-x509", "-key", "raiz.key", "-sha384", "-days", "3650", "-subj", "/CN=Raiz de teste", "-out", "raiz.pem", "-addext", "basicConstraints=critical,CA:TRUE");
  sh(d, "ecparam", "-name", "secp384r1", "-genkey", "-noout", "-out", "inter.key");
  sh(d, "req", "-new", "-key", "inter.key", "-subj", "/CN=Intermedio de teste", "-out", "inter.csr");
  sh(d, "x509", "-req", "-in", "inter.csr", "-CA", "raiz.pem", "-CAkey", "raiz.key", "-CAcreateserial", "-sha384", "-days", "3650", "-extfile", "inter.ext", "-out", "inter.pem");
  sh(d, "ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", "folha.key");
  sh(d, "req", "-new", "-key", "folha.key", "-subj", "/CN=Folha de teste", "-out", "folha.csr");
  sh(d, "x509", "-req", "-in", "folha.csr", "-CA", "inter.pem", "-CAkey", "inter.key", "-CAcreateserial", "-sha256", "-days", String(diasFolha), "-extfile", "folha.ext", "-out", "folha.pem");
  const der = (nome) => {
    const pem = readFileSync(join(d, nome + ".pem"), "utf8");
    return Buffer.from(pem.replace(/-----[^-]+-----|\s/g, ""), "base64");
  };
  const raiz = der("raiz"), inter = der("inter"), folha = der("folha");
  return {
    x5c: [folha, inter, raiz].map((b) => b.toString("base64")),
    raizSha256: createHash("sha256").update(raiz).digest("hex"),
    chaveFolha: createPrivateKey(readFileSync(join(d, "folha.key"))),
  };
}

const b64u = (b) => Buffer.from(b).toString("base64url");

export function assinar(cadeia, conteudo, { alg = "ES256", x5c = cadeia.x5c } = {}) {
  const cab = b64u(JSON.stringify({ alg, x5c }));
  const corpo = b64u(JSON.stringify(conteudo));
  const assinatura = sign("sha256", Buffer.from(cab + "." + corpo), { key: cadeia.chaveFolha, dsaEncoding: "ieee-p1363" });
  return `${cab}.${corpo}.${b64u(assinatura)}`;
}

export const ENV = {
  BUNDLE_ID: "com.vitoriafonseca.lume",
  PRODUTOS: "com.vitoriafonseca.lume.plus.mensal,com.vitoriafonseca.lume.plus.anual",
  LIMITE_DIARIO: "3",
  ANTHROPIC_API_KEY: "sk-ant-segredo",
};

export const transacaoAtiva = (extra = {}) => ({
  bundleId: ENV.BUNDLE_ID,
  productId: "com.vitoriafonseca.lume.plus.anual",
  originalTransactionId: "1000",
  expiresDate: Date.now() + 86_400_000,
  environment: "Production",
  ...extra,
});

export function kvDeMemoria() {
  const m = new Map();
  return { get: async (k) => m.get(k) ?? null, put: async (k, v) => void m.set(k, v), _m: m };
}

// StoreKit 2 signed transaction (JWS) verification.
//
// What IS checked here (plain logic):
//   1. The JWS has three parts, alg ES256, and an x5c header with exactly 3 certificates.
//   2. The last certificate (root) is byte-for-byte Apple's root: its SHA-256 fingerprint must equal
//      APPLE_ROOT_CA_G3_SHA256 (set as a secret from Apple's published certificate). No pin => refuse.
//   3. Leaf is signed by the intermediate, intermediate by the root, root by itself.
//   4. Intermediate is a CA. Intermediate and leaf carry Apple's marker extensions
//      (OIDs below, taken from Apple's open-source App Store Server Library as recalled, NOT
//      re-verified from this workspace: confirm against the library or a sandbox transaction).
//   5. Every certificate is inside its validity window at the transaction's signedDate.
//   6. The JWS signature verifies with the leaf's public key.
// What is NOT checked:
//   * Certificate revocation (OCSP/CRL). Apple's own library can do an online OCSP check; this does not.
//   * Whether Apple still considers the purchase valid right now (refunds after signing, renewals).
//     For that, add App Store Server Notifications v2 or the App Store Server API later.
import * as x509 from "npm:@peculiar/x509@1";

export const APPLE_LEAF_OID = "1.2.840.113635.100.6.11.1";
export const APPLE_INTERMEDIATE_OID = "1.2.840.113635.100.6.2.1";

export class StoreKitVerificationError extends Error {}

export interface StoreKitTransaction {
  transactionId: string;
  originalTransactionId: string;
  bundleId: string;
  productId: string;
  type?: string;
  purchaseDate?: number;
  expiresDate?: number;
  revocationDate?: number;
  signedDate: number;
  environment?: string;
  appAccountToken?: string;
  [key: string]: unknown;
}

function binToBytes(bin: string): Uint8Array<ArrayBuffer> {
  const out = new Uint8Array(new ArrayBuffer(bin.length));
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function b64urlToBytes(s: string): Uint8Array<ArrayBuffer> {
  if (!/^[A-Za-z0-9_-]*$/.test(s)) throw new StoreKitVerificationError("bad base64url");
  const pad = s.length % 4 === 0 ? "" : "=".repeat(4 - (s.length % 4));
  return binToBytes(atob(s.replace(/-/g, "+").replace(/_/g, "/") + pad));
}

function b64ToBytes(s: string): Uint8Array<ArrayBuffer> {
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(s)) throw new StoreKitVerificationError("bad base64 certificate");
  return binToBytes(atob(s));
}

function hex(bytes: ArrayBuffer): string {
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

export function normaliseFingerprint(value: string): string {
  return value.replace(/[^0-9a-fA-F]/g, "").toLowerCase();
}

function inWindow(cert: x509.X509Certificate, at: Date): boolean {
  return cert.notBefore.getTime() <= at.getTime() && at.getTime() <= cert.notAfter.getTime();
}

export async function verifyStoreKitJWS(jws: string, pinnedRootSha256: string): Promise<StoreKitTransaction> {
  const pin = normaliseFingerprint(pinnedRootSha256);
  if (pin.length !== 64) throw new StoreKitVerificationError("root pin not configured");

  const parts = jws.split(".");
  if (parts.length !== 3) throw new StoreKitVerificationError("not a compact JWS");
  const [h, p, s] = parts;

  let header: { alg?: string; x5c?: unknown };
  let payload: StoreKitTransaction;
  try {
    header = JSON.parse(new TextDecoder().decode(b64urlToBytes(h)));
    payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(p)));
  } catch {
    throw new StoreKitVerificationError("unreadable JWS");
  }
  if (header.alg !== "ES256") throw new StoreKitVerificationError("unexpected alg");
  if (!Array.isArray(header.x5c) || header.x5c.length !== 3 || !header.x5c.every((c) => typeof c === "string")) {
    throw new StoreKitVerificationError("x5c must hold 3 certificates");
  }

  const ders = (header.x5c as string[]).map(b64ToBytes);
  let leaf: x509.X509Certificate, intermediate: x509.X509Certificate, root: x509.X509Certificate;
  try {
    [leaf, intermediate, root] = ders.map((d) => new x509.X509Certificate(d));
  } catch {
    throw new StoreKitVerificationError("unparseable certificate");
  }

  // 2. Root pin.
  const rootFingerprint = hex(await crypto.subtle.digest("SHA-256", ders[2]));
  if (rootFingerprint !== pin) throw new StoreKitVerificationError("root certificate is not the pinned Apple root");

  // 3. Chain signatures.
  const chainOk = (await leaf.verify({ publicKey: intermediate.publicKey, signatureOnly: true })) &&
    (await intermediate.verify({ publicKey: root.publicKey, signatureOnly: true })) &&
    (await root.verify({ publicKey: root.publicKey, signatureOnly: true }));
  if (!chainOk) throw new StoreKitVerificationError("certificate chain signature invalid");

  // 4. Roles.
  const bc = intermediate.getExtension(x509.BasicConstraintsExtension);
  if (!bc || !bc.ca) throw new StoreKitVerificationError("intermediate is not a CA");
  if (!intermediate.getExtension(APPLE_INTERMEDIATE_OID)) throw new StoreKitVerificationError("intermediate missing Apple OID");
  if (!leaf.getExtension(APPLE_LEAF_OID)) throw new StoreKitVerificationError("leaf missing Apple OID");

  // 5. Validity at signing time.
  if (typeof payload.signedDate !== "number" || !Number.isFinite(payload.signedDate)) {
    throw new StoreKitVerificationError("missing signedDate");
  }
  const signedAt = new Date(payload.signedDate);
  if (![leaf, intermediate, root].every((c) => inWindow(c, signedAt))) {
    throw new StoreKitVerificationError("certificate not valid at signedDate");
  }
  if (payload.signedDate > Date.now() + 5 * 60 * 1000) throw new StoreKitVerificationError("signedDate in the future");

  // 6. JWS signature with the leaf key (JWS ES256 signatures are raw r||s, which WebCrypto expects).
  const sig = b64urlToBytes(s);
  if (sig.length !== 64) throw new StoreKitVerificationError("bad signature length");
  const key = await leaf.publicKey.export({ name: "ECDSA", namedCurve: "P-256" }, ["verify"]);
  const valid = await crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    sig,
    new TextEncoder().encode(`${h}.${p}`),
  );
  if (!valid) throw new StoreKitVerificationError("JWS signature invalid");

  if (typeof payload.originalTransactionId !== "string" || typeof payload.productId !== "string" ||
    typeof payload.bundleId !== "string" || typeof payload.transactionId !== "string") {
    throw new StoreKitVerificationError("payload missing fields");
  }
  return payload;
}

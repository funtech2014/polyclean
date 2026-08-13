/**
 * Minimal FCM HTTP v1 client for Deno edge functions — mints an OAuth2
 * access token from a Firebase service-account JSON (no Admin SDK
 * dependency) and sends push notifications one token at a time.
 */

export interface ServiceAccount {
  client_email: string;
  private_key: string;
  project_id: string;
}

function base64url(input: ArrayBuffer | string): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : new Uint8Array(input);
  let str = "";
  for (const b of bytes) str += String.fromCharCode(b);
  return btoa(str).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function importPrivateKey(pem: string): Promise<CryptoKey> {
  const pemBody = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s/g, "");
  const binaryDer = Uint8Array.from(atob(pemBody), (c) => c.charCodeAt(0));
  return crypto.subtle.importKey(
    "pkcs8",
    binaryDer.buffer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );
}

let cachedToken: { token: string; expiresAt: number } | null = null;

async function getFcmAccessToken(sa: ServiceAccount): Promise<string> {
  if (cachedToken && cachedToken.expiresAt > Date.now() + 30_000) {
    return cachedToken.token;
  }

  const header = { alg: "RS256", typ: "JWT" };
  const now = Math.floor(Date.now() / 1000);
  const claim = {
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  };

  const signingInput = `${base64url(JSON.stringify(header))}.${base64url(JSON.stringify(claim))}`;
  const key = await importPrivateKey(sa.private_key);
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(signingInput)
  );
  const jwt = `${signingInput}.${base64url(signature)}`;

  const resp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${jwt}`,
  });
  const data = await resp.json();
  if (!resp.ok) {
    throw new Error(`Failed to mint FCM access token: ${JSON.stringify(data)}`);
  }

  cachedToken = { token: data.access_token, expiresAt: Date.now() + data.expires_in * 1000 };
  return data.access_token;
}

export interface FcmSendResult {
  token: string;
  success: boolean;
  /** True when FCM reported the token as dead and it should be pruned. */
  shouldPrune: boolean;
}

/** Sends the same title/body to every token, individually (FCM v1 has no batch endpoint). */
export async function sendFcmMulticast(
  sa: ServiceAccount,
  tokens: string[],
  title: string,
  body: string
): Promise<FcmSendResult[]> {
  const accessToken = await getFcmAccessToken(sa);
  const results: FcmSendResult[] = [];

  for (const token of tokens) {
    try {
      const resp = await fetch(
        `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ message: { token, notification: { title, body } } }),
        }
      );
      if (resp.ok) {
        results.push({ token, success: true, shouldPrune: false });
      } else {
        const errBody = await resp.json().catch(() => ({}));
        const status = errBody?.error?.status;
        const shouldPrune = status === "UNREGISTERED" || status === "NOT_FOUND" || status === "INVALID_ARGUMENT";
        results.push({ token, success: false, shouldPrune });
      }
    } catch (_e) {
      results.push({ token, success: false, shouldPrune: false });
    }
  }

  return results;
}

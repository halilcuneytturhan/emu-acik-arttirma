// Supabase Edge Function: EMU Pro aboneliğini mağazadan doğrular.
//
// İstek (Authorization: Bearer <kullanıcı JWT>):
//   { "platform": "ios",     "transactionId": "..." }   (PurchaseDetails.purchaseID)
//   { "platform": "android", "purchaseToken": "..." }   (verificationData.serverVerificationData)
// Yanıt: { "pro": true|false, "productId": "...", "expiresAt": "<ISO>" }
//
// Gerekli sırlar (Supabase > Edge Functions > Secrets):
//   iOS:     APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER_ID, APPLE_IAP_PRIVATE_KEY (.p8 dosyasının içeriği)
//   Android: GOOGLE_SERVICE_ACCOUNT_JSON (hizmet hesabı JSON anahtarının tamamı)
//   İsteğe bağlı: APP_BUNDLE_ID (varsayılan com.emuacikartirma.app)
// Bir platformun sırları yoksa o platform için 503 döner; Pro VERİLMEZ.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { importPKCS8, SignJWT } from "https://esm.sh/jose@5.9.6";
import { appleEntitlement, type Entitlement, googleEntitlement, isEntitled } from "./verify_core.ts";

const BUNDLE = Deno.env.get("APP_BUNDLE_ID") ?? "com.emuacikartirma.app";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

class Unconfigured extends Error {}

async function appleCheck(transactionId: string): Promise<Entitlement | null> {
  // Panele yapıştırırken gelen boşluk / tırnak / satır sonları temizlenir.
  const clean = (v?: string) => v?.trim().replace(/^["']|["']$/g, "").trim();
  const kid = clean(Deno.env.get("APPLE_IAP_KEY_ID")), iss = clean(Deno.env.get("APPLE_IAP_ISSUER_ID"));
  const pem = clean(Deno.env.get("APPLE_IAP_PRIVATE_KEY"));
  if (!kid || !iss || !pem) throw new Unconfigured();
  const key = await importPKCS8(pem.replace(/\\n/g, "\n"), "ES256");
  const token = await new SignJWT({ bid: BUNDLE })
    .setProtectedHeader({ alg: "ES256", kid, typ: "JWT" })
    .setIssuer(iss).setAudience("appstoreconnect-v1").setIssuedAt().setExpirationTime("5m")
    .sign(key);
  // Önce canlı ortam; işlem orada yoksa (TestFlight / sandbox) sandbox'a bakılır.
  // Uygulama henüz mağazada yayında değilken canlı ortam 401 döner; o da sandbox'a düşer.
  for (const host of ["api.storekit.itunes.apple.com", "api.storekit-sandbox.itunes.apple.com"]) {
    const r = await fetch(`https://${host}/inApps/v1/subscriptions/${encodeURIComponent(transactionId)}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (r.status === 404 || (r.status === 401 && host.startsWith("api.storekit."))) continue;
    if (!r.ok) throw new Error(`apple_${r.status}`);
    return appleEntitlement(await r.json(), BUNDLE);
  }
  return null;
}

async function googleAccessToken(): Promise<string> {
  const raw = Deno.env.get("GOOGLE_SERVICE_ACCOUNT_JSON");
  if (!raw) throw new Unconfigured();
  const sa = JSON.parse(raw) as { client_email: string; private_key: string };
  const key = await importPKCS8(sa.private_key, "RS256");
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/androidpublisher" })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(sa.client_email).setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt().setExpirationTime("10m").sign(key);
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!r.ok) throw new Error(`google_token_${r.status}`);
  return (await r.json()).access_token;
}

async function googleCheck(purchaseToken: string): Promise<Entitlement | null> {
  const token = await googleAccessToken();
  const r = await fetch(
    `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${BUNDLE}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`,
    { headers: { Authorization: `Bearer ${token}` } },
  );
  if (r.status === 404 || r.status === 410) return null;
  if (!r.ok) throw new Error(`google_${r.status}`);
  return googleEntitlement(await r.json(), purchaseToken);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const url = Deno.env.get("SUPABASE_URL")!;
  const auth = req.headers.get("Authorization") ?? "";
  const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, { global: { headers: { Authorization: auth } } });
  const { data: { user } } = await userClient.auth.getUser();
  if (!user) return json({ error: "not_authenticated" }, 401);

  let body: { platform?: string; transactionId?: string; purchaseToken?: string };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  let ent: Entitlement | null;
  try {
    if (body.platform === "ios" && body.transactionId) ent = await appleCheck(body.transactionId);
    else if (body.platform === "android" && body.purchaseToken) ent = await googleCheck(body.purchaseToken);
    else return json({ error: "bad_request" }, 400);
  } catch (e) {
    if (e instanceof Unconfigured) return json({ error: "store_not_configured" }, 503);
    console.error("verify failed", e);
    return json({ error: "store_unreachable", detail: e instanceof Error ? e.message : String(e) }, 502);
  }

  if (ent) {
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { error } = await admin.schema("emu_aa").from("subscriptions").upsert({
      platform: body.platform,
      original_id: ent.originalId,
      user_id: user.id,
      product_id: ent.productId,
      expires_at: new Date(ent.expiresAt).toISOString(),
      active: ent.active,
      environment: ent.environment,
      updated_at: new Date().toISOString(),
    });
    if (error) console.error("subscriptions upsert", error);
  }

  return json({
    pro: isEntitled(ent),
    productId: ent?.productId ?? null,
    expiresAt: ent ? new Date(ent.expiresAt).toISOString() : null,
  });
});

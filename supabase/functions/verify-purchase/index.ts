// Supabase Edge Function: EMU Pro aboneliğini mağazadan doğrular.
//
// İstek (Authorization: Bearer <kullanıcı JWT>):
//   { "platform": "ios",     "transactionId": "..." }   (PurchaseDetails.purchaseID)
//   { "platform": "android", "purchaseToken": "..." }   (verificationData.serverVerificationData)
// Yanıt: { "pro": true|false, "productId": "...", "expiresAt": "<ISO>" }
//
// Elmas paketi (tüketilebilir) için "kind": "gems" eklenir; Android'de "productId" de:
//   { "kind": "gems", "platform": "ios", "transactionId": "..." }
//   { "kind": "gems", "platform": "android", "productId": "emu_gems_50", "purchaseToken": "..." }
// Hediye paketi için "kind": "gift" (emu_gift_150 / emu_gift_400). Yanıt: { "code": "ABCD2345", "gems": 150 }
// Yanıt: { "gems": 50, "granted": true }  (granted=false: bu işlem daha önce verilmiş)
//        { "gems": 0, "granted": false, "invalid": true }  (mağazada geçerli değil)
//
// Gerekli sırlar (Supabase > Edge Functions > Secrets):
//   iOS:     APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER_ID, APPLE_IAP_PRIVATE_KEY (.p8 dosyasının içeriği)
//   Android: GOOGLE_SERVICE_ACCOUNT_JSON (hizmet hesabı JSON anahtarının tamamı)
//   İsteğe bağlı: APP_BUNDLE_ID (varsayılan com.emuacikartirma.app)
// Bir platformun sırları yoksa o platform için 503 döner; Pro VERİLMEZ.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.4";
import { importPKCS8, SignJWT } from "https://esm.sh/jose@5.9.6";
import { appleEntitlement, decodeJws, type Entitlement, GEM_BUNDLES, GIFT_BUNDLES, giftCode, googleEntitlement, isEntitled } from "./verify_core.ts";

const isGemOrGift = (id: string) => id in GEM_BUNDLES || id in GIFT_BUNDLES;

const BUNDLE = Deno.env.get("APP_BUNDLE_ID") ?? "com.emuacikartirma.app";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

class Unconfigured extends Error {}

async function appleToken(): Promise<string> {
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
  return token;
}

async function appleCheck(transactionId: string): Promise<Entitlement | null> {
  const token = await appleToken();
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

interface GemTx {
  id: string;
  productId: string;
  environment: string;
}

/** Apple: tek işlemi getirir; elmas paketi, bu uygulamanın ve iade edilmemiş olmalı. */
async function appleGemCheck(transactionId: string): Promise<GemTx | null> {
  const token = await appleToken();
  for (const host of ["api.storekit.itunes.apple.com", "api.storekit-sandbox.itunes.apple.com"]) {
    const r = await fetch(`https://${host}/inApps/v1/transactions/${encodeURIComponent(transactionId)}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (r.status === 404 || (r.status === 401 && host.startsWith("api.storekit."))) continue;
    if (!r.ok) throw new Error(`apple_${r.status}`);
    const info = decodeJws((await r.json()).signedTransactionInfo);
    const productId = String(info.productId ?? "");
    if (info.bundleId !== BUNDLE || !isGemOrGift(productId) || info.revocationDate) return null;
    return { id: String(info.transactionId ?? transactionId), productId, environment: String(info.environment ?? "") };
  }
  return null;
}

/** Google: ürün satın alımı ödenmiş (purchaseState 0) olmalı. */
async function googleGemCheck(productId: string, purchaseToken: string): Promise<GemTx | null> {
  if (!isGemOrGift(productId)) return null;
  const token = await googleAccessToken();
  const r = await fetch(
    `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${BUNDLE}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`,
    { headers: { Authorization: `Bearer ${token}` } },
  );
  if (r.status === 404 || r.status === 410) return null;
  if (!r.ok) throw new Error(`google_${r.status}`);
  const p = await r.json();
  if (p.purchaseState !== 0) return null;
  return { id: String(p.orderId ?? purchaseToken), productId, environment: p.purchaseType === 0 ? "test" : "production" };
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

  let body: { kind?: string; platform?: string; productId?: string; transactionId?: string; purchaseToken?: string };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  if (body.kind === "gems") {
    let tx: GemTx | null;
    try {
      if (body.platform === "ios" && body.transactionId) tx = await appleGemCheck(body.transactionId);
      else if (body.platform === "android" && body.purchaseToken && body.productId) {
        tx = await googleGemCheck(body.productId, body.purchaseToken);
      } else return json({ error: "bad_request" }, 400);
    } catch (e) {
      if (e instanceof Unconfigured) return json({ error: "store_not_configured" }, 503);
      console.error("gem verify failed", e);
      return json({ error: "store_unreachable", detail: e instanceof Error ? e.message : String(e) }, 502);
    }
    if (!tx || !(tx.productId in GEM_BUNDLES)) return json({ gems: 0, granted: false, invalid: true });
    const gems = GEM_BUNDLES[tx.productId];
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { error } = await admin.schema("emu_aa").from("gem_purchases").insert({
      platform: body.platform,
      transaction_id: tx.id,
      user_id: user.id,
      product_id: tx.productId,
      gems,
      environment: tx.environment,
    });
    if (error) {
      if (error.code === "23505") return json({ gems, granted: false }); // zaten verilmiş
      console.error("gem_purchases insert", error);
      return json({ error: "db_error" }, 500);
    }
    return json({ gems, granted: true });
  }

  if (body.kind === "gift") {
    let tx: GemTx | null;
    try {
      if (body.platform === "ios" && body.transactionId) tx = await appleGemCheck(body.transactionId);
      else if (body.platform === "android" && body.purchaseToken && body.productId) {
        tx = await googleGemCheck(body.productId, body.purchaseToken);
      } else return json({ error: "bad_request" }, 400);
    } catch (e) {
      if (e instanceof Unconfigured) return json({ error: "store_not_configured" }, 503);
      console.error("gift verify failed", e);
      return json({ error: "store_unreachable", detail: e instanceof Error ? e.message : String(e) }, 502);
    }
    if (!tx || !(tx.productId in GIFT_BUNDLES)) return json({ invalid: true });
    const gems = GIFT_BUNDLES[tx.productId];
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const table = () => admin.schema("emu_aa").from("gift_codes");
    // Aynı işlem tekrar gelirse (yeniden deneme) aynı kod döner.
    const { data: old } = await table().select("code, gems").eq("platform", body.platform).eq("transaction_id", tx.id).maybeSingle();
    if (old) return json({ code: old.code, gems: old.gems });
    for (let i = 0; i < 5; i++) {
      const code = giftCode();
      const { error } = await table().insert({
        code,
        gems,
        from_user: user.id,
        platform: body.platform,
        transaction_id: tx.id,
      });
      if (!error) return json({ code, gems });
      if (error.code !== "23505") {
        console.error("gift_codes insert", error);
        return json({ error: "db_error" }, 500);
      }
      const { data: again } = await table().select("code, gems").eq("platform", body.platform).eq("transaction_id", tx.id).maybeSingle();
      if (again) return json({ code: again.code, gems: again.gems });
    }
    return json({ error: "db_error" }, 500);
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

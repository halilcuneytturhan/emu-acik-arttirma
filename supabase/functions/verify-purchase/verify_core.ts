// verify-purchase için mağazadan bağımsız saf mantık (test edilebilir).

/** Elmas paketleri (tüketilebilir): ürün kimliği → elmas. Uygulamadaki Store.gemBundles ile aynı. */
export const GEM_BUNDLES: Record<string, number> = { emu_gems_50: 50, emu_gems_150: 150, emu_gems_400: 400 };

/** Hediye elmas paketleri: alan kişiye değil, üretilen koda yazılır. */
export const GIFT_BUNDLES: Record<string, number> = { emu_gift_150: 150, emu_gift_400: 400 };

/** Karışması kolay harfler (0/O, 1/I) olmadan 10 haneli kod: EMU-XXXX-XXXX gibi gösterilir. */
export function giftCode(rand: (n: number) => number = (n) => Math.floor(Math.random() * n)): string {
  const abc = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let s = "";
  for (let i = 0; i < 8; i++) s += abc[rand(abc.length)];
  return s;
}

export const PRO_IDS = new Set(["emu_pro_weekly", "emu_pro_monthly", "emu_pro_yearly"]);

export interface Entitlement {
  originalId: string;
  productId: string;
  expiresAt: number; // ms
  active: boolean;
  environment: string;
}

/** JWS'nin (imzalı JSON) yük kısmını çözer. Veri Apple'dan TLS ile geldiği için imza ayrıca doğrulanmaz. */
export function decodeJws(jws: string): Record<string, unknown> {
  const part = jws.split(".")[1];
  if (!part) throw new Error("bad_jws");
  const b64 = part.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(part.length / 4) * 4, "=");
  return JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(b64), (c) => c.charCodeAt(0))));
}

// App Store Server API "Get All Subscription Statuses" durum kodları:
// 1 aktif, 2 süresi doldu, 3 ödeme sorunu (yeniden deneniyor), 4 ek süre, 5 iade/iptal.
const APPLE_ACTIVE = new Set([1, 4]);

/** Apple yanıtından EMU Pro hakkını çıkarır; birden fazla varsa bitişi en geç olan. */
export function appleEntitlement(
  body: { environment?: string; data?: { lastTransactions?: { status: number; signedTransactionInfo: string; signedRenewalInfo?: string }[] }[] },
  bundleId: string,
): Entitlement | null {
  let best: Entitlement | null = null;
  for (const group of body.data ?? []) {
    for (const t of group.lastTransactions ?? []) {
      const info = decodeJws(t.signedTransactionInfo);
      const productId = String(info.productId ?? "");
      if (!PRO_IDS.has(productId) || info.bundleId !== bundleId) continue;
      let expiresAt = Number(info.expiresDate ?? 0);
      // Ek süredeyken (4) hak, ek sürenin sonuna kadar sürer.
      if (t.status === 4 && t.signedRenewalInfo) {
        expiresAt = Math.max(expiresAt, Number(decodeJws(t.signedRenewalInfo).gracePeriodExpiresDate ?? 0));
      }
      const e: Entitlement = {
        originalId: String(info.originalTransactionId),
        productId,
        expiresAt,
        active: APPLE_ACTIVE.has(t.status),
        environment: String(info.environment ?? body.environment ?? ""),
      };
      if (!best || e.expiresAt > best.expiresAt) best = e;
    }
  }
  return best;
}

const GOOGLE_ACTIVE = new Set(["SUBSCRIPTION_STATE_ACTIVE", "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"]);

/** Google Play subscriptionsv2 yanıtından EMU Pro hakkını çıkarır. */
export function googleEntitlement(
  body: { subscriptionState?: string; testPurchase?: unknown; lineItems?: { productId: string; expiryTime: string }[] },
  purchaseToken: string,
): Entitlement | null {
  let best: Entitlement | null = null;
  for (const li of body.lineItems ?? []) {
    if (!PRO_IDS.has(li.productId)) continue;
    const expiresAt = Date.parse(li.expiryTime);
    if (!best || expiresAt > best.expiresAt) {
      best = {
        originalId: purchaseToken,
        productId: li.productId,
        expiresAt,
        active: GOOGLE_ACTIVE.has(body.subscriptionState ?? ""),
        environment: body.testPurchase ? "test" : "production",
      };
    }
  }
  return best;
}

/** Durum "aktif" dese bile bitiş geçmişse hak yoktur. */
export function isEntitled(e: Entitlement | null, now = Date.now()): boolean {
  return !!e && e.active && e.expiresAt > now;
}

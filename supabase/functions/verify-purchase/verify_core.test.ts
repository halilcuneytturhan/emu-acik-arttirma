import { assertEquals } from "jsr:@std/assert@1";
import { appleEntitlement, googleEntitlement, isEntitled } from "./verify_core.ts";

const jws = (payload: unknown) =>
  `e30.${btoa(JSON.stringify(payload)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "")}.sig`;
const B = "com.emuacikartirma.app";
const now = Date.now();

Deno.test("apple: aktif abonelik hak verir", () => {
  const e = appleEntitlement({
    data: [{ lastTransactions: [{ status: 1, signedTransactionInfo: jws({ productId: "emu_pro_monthly", bundleId: B, originalTransactionId: "100", expiresDate: now + 86400000, environment: "Sandbox" }) }] }],
  }, B);
  assertEquals(e?.originalId, "100");
  assertEquals(isEntitled(e), true);
});

Deno.test("apple: süresi dolmuş / iade edilmiş hak vermez", () => {
  for (const status of [2, 3, 5]) {
    const e = appleEntitlement({
      data: [{ lastTransactions: [{ status, signedTransactionInfo: jws({ productId: "emu_pro_weekly", bundleId: B, originalTransactionId: "1", expiresDate: now + 1000 }) }] }],
    }, B);
    assertEquals(isEntitled(e), false);
  }
});

Deno.test("apple: ek süre bitişe kadar geçerli", () => {
  const e = appleEntitlement({
    data: [{ lastTransactions: [{
      status: 4,
      signedTransactionInfo: jws({ productId: "emu_pro_weekly", bundleId: B, originalTransactionId: "1", expiresDate: now - 1000 }),
      signedRenewalInfo: jws({ gracePeriodExpiresDate: now + 3600000 }),
    }] }],
  }, B);
  assertEquals(isEntitled(e), true);
});

Deno.test("apple: başka uygulamanın ürünü sayılmaz", () => {
  const e = appleEntitlement({
    data: [{ lastTransactions: [{ status: 1, signedTransactionInfo: jws({ productId: "emu_pro_weekly", bundleId: "com.baska.app", originalTransactionId: "1", expiresDate: now + 1000 }) }] }],
  }, B);
  assertEquals(e, null);
});

Deno.test("google: aktif ve süresi dolmuş", () => {
  const exp = new Date(now + 86400000).toISOString();
  const a = googleEntitlement({ subscriptionState: "SUBSCRIPTION_STATE_ACTIVE", lineItems: [{ productId: "emu_pro_yearly", expiryTime: exp }] }, "tok");
  assertEquals(isEntitled(a), true);
  const b = googleEntitlement({ subscriptionState: "SUBSCRIPTION_STATE_EXPIRED", lineItems: [{ productId: "emu_pro_yearly", expiryTime: exp }] }, "tok");
  assertEquals(isEntitled(b), false);
  const c = googleEntitlement({ subscriptionState: "SUBSCRIPTION_STATE_ACTIVE", lineItems: [{ productId: "emu_pro_yearly", expiryTime: new Date(now - 1000).toISOString() }] }, "tok");
  assertEquals(isEntitled(c), false);
});

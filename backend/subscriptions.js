// Obuna xaridini Apple va Google serverida tekshirish.
// Muhit o'zgaruvchilari:
//   APPLE_SHARED_SECRET            — App Store Connect → In-App Purchases → App-Specific Shared Secret
//   GOOGLE_SERVICE_ACCOUNT_JSON    — Play Console API ruxsatli service account JSON (matni yoki fayl yo'li)
//   ANDROID_PACKAGE                — default: uz.hamyon
// Faqat Node built-in modullari ishlatiladi.

const crypto = require("node:crypto");
const fs = require("node:fs");

const APPLE_PROD = "https://buy.itunes.apple.com/verifyReceipt";
const APPLE_SANDBOX = "https://sandbox.itunes.apple.com/verifyReceipt";
const ANDROID_PACKAGE = process.env.ANDROID_PACKAGE || "uz.hamyon";
const PRODUCTS = new Set(["hamyon_premium_monthly", "hamyon_premium_yearly"]);

function allowedProduct(id) {
  return PRODUCTS.has(id);
}

// Apple: receipt ichidagi eng uzun muddatli shu mahsulot yozuvining tugash vaqti (ms).
async function verifyApple(receipt, productId, fetchImpl = fetch) {
  const secret = process.env.APPLE_SHARED_SECRET;
  if (!secret) return { ok: false, status: 501, message: "Apple tekshiruvi sozlanmagan" };
  const payload = JSON.stringify({ "receipt-data": receipt, password: secret, "exclude-old-transactions": true });
  const post = (url) => fetchImpl(url, { method: "POST", headers: { "content-type": "application/json" }, body: payload }).then((r) => r.json());

  let j = await post(APPLE_PROD);
  if (j.status === 21007) j = await post(APPLE_SANDBOX); // sandbox receipt
  if (j.status !== 0) return { ok: false, status: 402, message: `Apple receipt rad etildi (${j.status})` };

  const items = (j.latest_receipt_info || []).filter((i) => i.product_id === productId);
  const expiresAt = items.reduce((max, i) => Math.max(max, Number(i.expires_date_ms || 0)), 0);
  return { ok: expiresAt > Date.now(), expiresAt, status: 200 };
}

function b64url(buf) {
  return Buffer.from(buf).toString("base64url");
}

let cachedGoogleToken = null;
async function googleAccessToken(fetchImpl = fetch) {
  if (cachedGoogleToken && cachedGoogleToken.exp > Date.now() + 60_000) return cachedGoogleToken.value;
  const raw = process.env.GOOGLE_SERVICE_ACCOUNT_JSON;
  if (!raw) return null;
  const sa = JSON.parse(raw.trim().startsWith("{") ? raw : fs.readFileSync(raw, "utf8"));
  const now = Math.floor(Date.now() / 1000);
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const signature = b64url(crypto.sign("RSA-SHA256", Buffer.from(`${header}.${claims}`), sa.private_key));
  const r = await fetchImpl("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${header}.${claims}.${signature}` }),
  });
  if (!r.ok) throw new Error(`google_token_${r.status}`);
  const j = await r.json();
  cachedGoogleToken = { value: j.access_token, exp: Date.now() + j.expires_in * 1000 };
  return cachedGoogleToken.value;
}

// Google: purchaseToken bo'yicha obuna holati (subscriptionsv2).
async function verifyGoogle(purchaseToken, productId, fetchImpl = fetch) {
  const access = await googleAccessToken(fetchImpl);
  if (!access) return { ok: false, status: 501, message: "Google tekshiruvi sozlanmagan" };
  const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${ANDROID_PACKAGE}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`;
  const r = await fetchImpl(url, { headers: { authorization: `Bearer ${access}` } });
  if (!r.ok) return { ok: false, status: 402, message: `Google xaridni topmadi (${r.status})` };
  const j = await r.json();
  const item = (j.lineItems || []).find((i) => i.productId === productId);
  if (!item) return { ok: false, status: 402, message: "Mahsulot mos kelmadi" };
  const expiresAt = Date.parse(item.expiryTime || "");
  return { ok: expiresAt > Date.now(), expiresAt, status: 200 };
}

async function verifySubscription(body, fetchImpl = fetch) {
  const { platform, productId, receipt } = body || {};
  if (!allowedProduct(productId)) return { status: 400, body: { active: false, message: "Noma'lum mahsulot" } };
  if (!receipt || typeof receipt !== "string" || receipt.length > 20000) return { status: 400, body: { active: false, message: "receipt yo'q" } };

  let res;
  if (platform === "ios") res = await verifyApple(receipt, productId, fetchImpl);
  else if (platform === "android") res = await verifyGoogle(receipt, productId, fetchImpl);
  else return { status: 400, body: { active: false, message: "platform noto'g'ri" } };

  if (res.status !== 200) return { status: res.status, body: { active: false, message: res.message } };
  if (!res.ok) return { status: 200, body: { active: false, message: "Obuna faol emas" } };
  return { status: 200, body: { active: true, expiresAt: res.expiresAt } };
}

module.exports = { verifySubscription, verifyApple, verifyGoogle, allowedProduct };

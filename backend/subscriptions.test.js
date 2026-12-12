const test = require("node:test");
const assert = require("node:assert");
const { verifySubscription } = require("./subscriptions");

test("noma'lum mahsulot rad etiladi", async () => {
  const r = await verifySubscription({ platform: "ios", productId: "evil", receipt: "x" });
  assert.equal(r.status, 400);
  assert.equal(r.body.active, false);
});

test("receipt bo'lmasa 400", async () => {
  const r = await verifySubscription({ platform: "android", productId: "hamyon_premium_monthly" });
  assert.equal(r.status, 400);
});

test("platform noto'g'ri bo'lsa 400", async () => {
  const r = await verifySubscription({ platform: "web", productId: "hamyon_premium_monthly", receipt: "abc" });
  assert.equal(r.status, 400);
});

test("Apple: muddati o'tgan obuna faol emas, sandbox fallback ishlaydi", async () => {
  process.env.APPLE_SHARED_SECRET = "s";
  const { verifyApple } = require("./subscriptions");
  const calls = [];
  const fake = async (url) => {
    calls.push(url);
    const body = calls.length === 1
      ? { status: 21007 }
      : { status: 0, latest_receipt_info: [{ product_id: "hamyon_premium_monthly", expires_date_ms: String(Date.now() + 86400000) }] };
    return { json: async () => body };
  };
  const r = await verifyApple("rcpt", "hamyon_premium_monthly", fake);
  assert.equal(calls.length, 2);
  assert.match(calls[1], /sandbox/);
  assert.equal(r.ok, true);
});

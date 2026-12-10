const test = require("node:test");
const assert = require("node:assert");
const os = require("node:os");
const path = require("node:path");
const fs = require("node:fs");

process.env.DATA_DIR = fs.mkdtempSync(path.join(os.tmpdir(), "ah-"));
const { server } = require("./server");

const TOKEN_A = "a".repeat(32);
const TOKEN_B = "b".repeat(32);

async function call(port, p, token, body) {
  const r = await fetch(`http://127.0.0.1:${port}${p}`, {
    method: "POST", headers: { authorization: `Bearer ${token}`, "content-type": "application/json" }, body: JSON.stringify(body),
  });
  return [r.status, await r.json()];
}

test("sinxron: ikki qurilma, LWW, izolyatsiya", async () => {
  await new Promise((r) => server.listen(0, r));
  const port = server.address().port;
  try {
    // 1-qurilma yozadi
    let [s, j] = await call(port, "/sync", TOKEN_A, { since: 0, changes: [
      { kind: "txn", id: "t1", data: { amount: 1000 }, updated_at: 100, deleted: false },
      { kind: "bad", id: "x", data: {}, updated_at: 1 },
    ] });
    assert.equal(s, 200); assert.equal(j.accepted, 1); const c1 = j.cursor;

    // 2-qurilma (o'sha token) hammasini oladi
    [, j] = await call(port, "/sync", TOKEN_A, { since: 0, changes: [] });
    assert.equal(j.changes.length, 1); assert.equal(j.changes[0].data.amount, 1000);

    // eski versiya rad etiladi, yangisi qabul qilinadi
    [, j] = await call(port, "/sync", TOKEN_A, { since: c1, changes: [{ kind: "txn", id: "t1", data: { amount: 5 }, updated_at: 50 }] });
    assert.equal(j.accepted, 0); assert.equal(j.changes.length, 0);
    [, j] = await call(port, "/sync", TOKEN_A, { since: c1, changes: [{ kind: "txn", id: "t1", data: { amount: 2000 }, updated_at: 200, deleted: true }] });
    assert.equal(j.accepted, 1); assert.equal(j.changes[0].deleted, 1);

    // boshqa foydalanuvchi ko'rmaydi
    [, j] = await call(port, "/sync", TOKEN_B, { since: 0, changes: [] });
    assert.equal(j.changes.length, 0);

    // tokensiz — 401
    const r = await fetch(`http://127.0.0.1:${port}/sync`, { method: "POST", body: "{}" });
    assert.equal(r.status, 401);

    // AI parse
    [s, j] = await call(port, "/ai/parse", TOKEN_A, { text: "Taksi 15 ming" });
    assert.equal(j.kind, "expense"); assert.equal(j.amount, 15000);

    // AI kalitsiz chek — 501
    [s] = await call(port, "/ai/receipt", TOKEN_A, { imageBase64: "abc" });
    assert.equal(s, 501);

    // Billing profile, public catalog va native store account binding.
    let billingResponse = await fetch(`http://127.0.0.1:${port}/billing/me`, {
      headers: { authorization: `Bearer ${TOKEN_A}` },
    });
    let billingProfile = await billingResponse.json();
    assert.equal(billingResponse.status, 200);
    assert.equal(billingProfile.plan, "free");
    billingResponse = await fetch(`http://127.0.0.1:${port}/billing/store/account`, {
      method: "POST",
      headers: { authorization: `Bearer ${TOKEN_A}`, "content-type": "application/json" },
      body: "{}",
    });
    const storeAccount = await billingResponse.json();
    assert.match(storeAccount.googlePlayAccountId, /^[a-f0-9]{64}$/);
    assert.match(storeAccount.appStoreAccountToken, /^[0-9a-f-]{36}$/);
    billingResponse = await fetch(`http://127.0.0.1:${port}/billing/catalog`);
    const catalog = await billingResponse.json();
    assert.equal(billingResponse.status, 200);
    assert.equal(catalog.plans.length, 2);
  } finally {
    server.close();
  }
});

// Hamyon — sinxronlash, AI va billing serveri (Node 22+).
//   PORT=8080 ANTHROPIC_API_KEY=... node server.js
// Ma'lumotlar ./data/<token-hash>.json fayllarida saqlanadi (kichik va o'rta yuklama uchun yetarli;
// katta miqyosda Postgres'ga ko'chirish oson — store() / load() ni almashtiring).

const http = require("node:http");
const fs = require("node:fs");
const path = require("node:path");
const crypto = require("node:crypto");
const { parse } = require("./parser");
const { verifySubscription } = require("./subscriptions");
const billing = require("./billing");

const PORT = parseInt(process.env.PORT || "8080", 10);
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, "data");
const AI_KEY = process.env.ANTHROPIC_API_KEY || "";
const AI_MODEL = process.env.ANTHROPIC_MODEL || "claude-haiku-5-5";
const MAX_BODY = 8 * 1024 * 1024;

fs.mkdirSync(DATA_DIR, { recursive: true });

const KINDS = new Set(["txn", "category", "account", "transfer", "debt", "goal", "habit", "task", "product", "stock", "event"]);
const cache = new Map();

function userFile(token) {
  const h = crypto.createHash("sha256").update(token).digest("hex").slice(0, 32);
  return path.join(DATA_DIR, `${h}.json`);
}
function load(token) {
  const f = userFile(token);
  if (cache.has(f)) return cache.get(f);
  let db = { seq: 0, rows: {} };
  try { db = JSON.parse(fs.readFileSync(f, "utf8")); } catch { /* yangi foydalanuvchi */ }
  cache.set(f, db);
  return db;
}
function store(token, db) {
  const f = userFile(token);
  const tmp = f + ".tmp";
  fs.writeFileSync(tmp, JSON.stringify(db));
  fs.renameSync(tmp, f);
}

function send(res, code, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(code, { "content-type": "application/json; charset=utf-8", "access-control-allow-origin": "*", "access-control-allow-headers": "authorization, content-type" });
  res.end(body);
}
function readBody(req) {
  return new Promise((resolve, reject) => {
    let size = 0; const chunks = [];
    req.on("data", (c) => { size += c.length; if (size > MAX_BODY) { reject(new Error("too_large")); req.destroy(); } else chunks.push(c); });
    req.on("end", () => {
      try {
        const raw = Buffer.concat(chunks).toString("utf8");
        if ((req.headers["content-type"] || "").includes("application/x-www-form-urlencoded")) {
          resolve(Object.fromEntries(new URLSearchParams(raw)));
        } else {
          resolve(raw ? JSON.parse(raw) : {});
        }
      } catch { reject(new Error("bad_json")); }
    });
    req.on("error", reject);
  });
}
function tokenOf(req) {
  const h = req.headers.authorization || "";
  const t = h.startsWith("Bearer ") ? h.slice(7).trim() : "";
  return /^[A-Za-z0-9_-]{24,128}$/.test(t) ? t : null;
}

// Oxirgi yozuv g'olib (updated_at bo'yicha). Server har bir qabul qilingan yozuvga seq beradi,
// mijoz esa "since" kursori bilan faqat yangi o'zgarishlarni oladi.
function sync(token, body) {
  const db = load(token);
  const since = Number(body.since) || 0;
  const incoming = Array.isArray(body.changes) ? body.changes : [];
  let accepted = 0;
  for (const c of incoming) {
    if (!c || typeof c.id !== "string" || !KINDS.has(c.kind)) continue;
    const key = `${c.kind}:${c.id}`;
    const cur = db.rows[key];
    const updatedAt = Number(c.updated_at) || 0;
    if (cur && cur.updated_at > updatedAt) continue;
    db.seq += 1;
    db.rows[key] = { kind: c.kind, id: c.id, data: c.data ?? {}, updated_at: updatedAt, deleted: c.deleted ? 1 : 0, seq: db.seq };
    accepted++;
  }
  if (accepted) store(token, db);
  const changes = Object.values(db.rows).filter((r) => r.seq > since);
  return { cursor: db.seq, accepted, changes };
}

async function receipt(body) {
  if (!AI_KEY) return [501, { error: "ai_disabled", message: "Serverda ANTHROPIC_API_KEY sozlanmagan" }];
  const img = String(body.imageBase64 || "");
  if (!img) return [400, { error: "no_image" }];
  const prompt = `Bu chek yoki to'lov skrinshoti. Faqat JSON qaytaring:
{"total": number, "currency": "UZS|USD|RUB|EUR", "merchant": string|null, "date": "YYYY-MM-DD"|null,
 "category": "food|transport|home|phone|shopping|health|education|fun|credit|other",
 "items": [{"name": string, "price": number}]}
Summani so'mda butun son sifatida yozing. Chek bo'lmasa {"total": null} qaytaring.`;
  const r = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: { "x-api-key": AI_KEY, "anthropic-version": "2023-06-01", "content-type": "application/json" },
    body: JSON.stringify({
      model: AI_MODEL, max_tokens: 1024,
      messages: [{ role: "user", content: [
        { type: "image", source: { type: "base64", media_type: body.mime || "image/jpeg", data: img } },
        { type: "text", text: prompt },
      ] }],
    }),
  });
  if (!r.ok) return [502, { error: "ai_upstream", status: r.status }];
  const j = await r.json();
  const text = (j.content || []).map((b) => b.text || "").join("");
  const m = text.match(/\{[\s\S]*\}/);
  if (!m) return [422, { error: "ai_unparsable" }];
  try { return [200, JSON.parse(m[0])]; } catch { return [422, { error: "ai_unparsable" }]; }
}

const server = http.createServer(async (req, res) => {
  try {
    if (req.method === "OPTIONS") return send(res, 204, {});
    const url = new URL(req.url, "http://x");
    if (req.method === "GET" && url.pathname === "/health") return send(res, 200, { ok: true, ai: !!AI_KEY });
    if (req.method === "GET" && url.pathname === "/billing/catalog") return send(res, 200, { plans: billing.catalog() });
    if (req.method === "GET" && url.pathname === "/billing/me") {
      const token = tokenOf(req); if (!token) return send(res, 401, { error: "unauthorized" });
      return send(res, 200, billing.getSubscription(token));
    }
    if (req.method !== "POST") return send(res, 404, { error: "not_found" });

    const body = await readBody(req);
    if (url.pathname === "/billing/click") {
      const result = String(body.action) === "0" ? billing.clickPrepare(body) : billing.clickComplete(body);
      if (result.error === 0 && result.error_note === "Success" && String(body.action) === "1") {
        const order = billing.getOrder(body.merchant_trans_id);
        if (order) await billing.sendTelegramMessage(order.userId, "Hamyon Premium obunangiz muvaffaqiyatli faollashtirildi.");
      }
      return send(res, 200, result);
    }
    if (url.pathname === "/billing/payme") {
      if (!billing.paymeAuthorized(req.headers.authorization)) return send(res, 200, {
        jsonrpc: "2.0", id: body.id ?? null,
        error: { code: -32504, message: { uz: "Ruxsat yo'q", ru: "Нет доступа", en: "Unauthorized" } },
      });
      const result = billing.paymeRpc(body);
      if (body.method === "PerformTransaction" && !result.error) {
        const tx = result.result && result.result.transaction;
        if (tx) {
          const order = billing.getOrder(tx);
          if (order) await billing.sendTelegramMessage(order.userId, "Hamyon Premium obunangiz muvaffaqiyatli faollashtirildi.");
        }
      }
      return send(res, 200, result);
    }
    if (url.pathname === "/telegram/webhook") {
      const expected = process.env.TELEGRAM_WEBHOOK_SECRET || "";
      if (!expected || req.headers["x-telegram-bot-api-secret-token"] !== expected) return send(res, 403, { ok: false });
      const message = body.message || body.edited_message;
      if (message && message.chat && message.text) {
        const result = billing.linkTelegramStart(message.text, message.chat.id);
        const tokenValue = process.env.TELEGRAM_BOT_TOKEN;
        if (tokenValue) {
          const text = result.linked ? "Hamyon hisobingiz Telegram bilan muvaffaqiyatli bog'landi. Obuna xabarlari shu yerga keladi." :
            (result.expired ? "Ulanish kodi eskirgan. Hamyon ilovasidan yangi kod oling." : "Hamyonni ulash uchun ilovadagi tugma orqali botga kiring.");
          await fetch("https://api.telegram.org/bot" + tokenValue + "/sendMessage", {
            method: "POST", headers: { "content-type": "application/json" },
            body: JSON.stringify({ chat_id: message.chat.id, text }),
          });
        }
      }
      return send(res, 200, { ok: true });
    }
    if (url.pathname === "/billing/apple/notifications") {
      try {
        const result = await billing.processAppleNotification(body);
        if (result.userId) {
          const message = result.active ? "Apple obunangiz yangilandi." : "Apple obunangizning holati o'zgardi. Hamyon Premium holatini tekshiring.";
          await billing.sendTelegramMessage(result.userId, message);
        }
        return send(res, 200, { received: true });
      } catch (e) { return send(res, e.status || 500, { error: e.message }); }
    }
    if (url.pathname === "/billing/google/rtdn") {
      try {
        const result = await billing.processGooglePlayNotification(body, req.headers.authorization);
        if (result.userId) {
          const message = result.active ? "Google Play obunangiz yangilandi." : "Google Play obunangizning holati o'zgardi. Hamyon Premium holatini tekshiring.";
          await billing.sendTelegramMessage(result.userId, message);
        }
        return send(res, 200, { received: true });
      } catch (e) { return send(res, e.status || 500, { error: e.message }); }
    }

    const token = tokenOf(req);
    if (!token) return send(res, 401, { error: "unauthorized" });
    if (url.pathname === "/billing/orders") {
      try { return send(res, 201, billing.createOrder(token, body.planId, body.provider)); }
      catch (e) { return send(res, e.status || 500, { error: e.message }); }
    }
    if (url.pathname === "/billing/store/account") return send(res, 200, billing.storeAccountIdentifiers(token));
    if (url.pathname === "/billing/store/verify") {
      try {
        const result = await billing.verifyStorePurchase(token, body);
        await billing.sendTelegramMessage(billing.userId(token), "Hamyon Premium obunangiz App Store / Google Play orqali tasdiqlandi.");
        return send(res, 200, result);
      } catch (e) { return send(res, e.status || 502, { error: e.message }); }
    }
    if (url.pathname === "/telegram/link") {
      try { return send(res, 200, billing.createTelegramLink(token, process.env.TELEGRAM_BOT_USERNAME)); }
      catch (e) { return send(res, e.status || 500, { error: e.message }); }
    }
    if (url.pathname === "/sync") return send(res, 200, sync(token, body));
    if (url.pathname === "/ai/parse") return send(res, 200, parse(String(body.text || ""), body.now ? new Date(body.now) : new Date()));
    if (url.pathname === "/subscription/verify") { const r = await verifySubscription(body); return send(res, r.status, r.body); }
    if (url.pathname === "/ai/receipt") { const [code, obj] = await receipt(body); return send(res, code, obj); }
    return send(res, 404, { error: "not_found" });
  } catch (e) {
    const code = e.status || (e.message === "too_large" ? 413 : e.message === "bad_json" ? 400 : 500);
    if (code === 500) console.error(e);
    send(res, code, { error: e.message });
  }
});

if (require.main === module) server.listen(PORT, () => console.log(`Hamyon server :${PORT} (AI: ${AI_KEY ? "yoqilgan" : "o'chiq"})`));
module.exports = { server, sync };

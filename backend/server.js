// Hamyon — sinxronlash va AI serveri (bog'liqliksiz, Node 18+).
//   PORT=8080 ANTHROPIC_API_KEY=... node server.js
// Ma'lumotlar ./data/<token-hash>.json fayllarida saqlanadi (kichik va o'rta yuklama uchun yetarli;
// katta miqyosda Postgres'ga ko'chirish oson — store() / load() ni almashtiring).

const http = require("node:http");
const fs = require("node:fs");
const path = require("node:path");
const crypto = require("node:crypto");
const { parse } = require("./parser");
const { verifySubscription } = require("./subscriptions");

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
    req.on("end", () => { try { resolve(chunks.length ? JSON.parse(Buffer.concat(chunks).toString("utf8")) : {}); } catch { reject(new Error("bad_json")); } });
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
    if (req.method !== "POST") return send(res, 404, { error: "not_found" });

    const token = tokenOf(req);
    if (!token) return send(res, 401, { error: "unauthorized" });
    const body = await readBody(req);

    if (url.pathname === "/sync") return send(res, 200, sync(token, body));
    if (url.pathname === "/ai/parse") return send(res, 200, parse(String(body.text || ""), body.now ? new Date(body.now) : new Date()));
    if (url.pathname === "/subscription/verify") { const r = await verifySubscription(body); return send(res, r.status, r.body); }
    if (url.pathname === "/ai/receipt") { const [code, obj] = await receipt(body); return send(res, code, obj); }
    return send(res, 404, { error: "not_found" });
  } catch (e) {
    const code = e.message === "too_large" ? 413 : e.message === "bad_json" ? 400 : 500;
    if (code === 500) console.error(e);
    send(res, code, { error: e.message });
  }
});

if (require.main === module) server.listen(PORT, () => console.log(`Hamyon server :${PORT} (AI: ${AI_KEY ? "yoqilgan" : "o'chiq"})`));
module.exports = { server, sync };

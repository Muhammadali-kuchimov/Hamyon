// O'zbekcha erkin matnni (ovoz yoki yozuv) tuzilgan yozuvga aylantiradi.
// Flutter ilovadagi lib/ai/parser.dart bilan bir xil mantiq — o'zgartirsangiz, ikkalasini ham yangilang.

const UNITS = {
  bir: 1, ikki: 2, uch: 3, "to'rt": 4, tort: 4, besh: 5, olti: 6, yetti: 7, sakkiz: 8,
  "to'qqiz": 9, toqqiz: 9, "o'n": 10, on: 10, yigirma: 20, "o'ttiz": 30, ottiz: 30, qirq: 40,
  ellik: 50, oltmish: 60, yetmish: 70, sakson: 80, "to'qson": 90, toqson: 90,
};
const MULT = { ming: 1e3, mingta: 1e3, k: 1e3, mln: 1e6, million: 1e6, milyon: 1e6, mlrd: 1e9, milliard: 1e9 };
const CURRENCY = { "so'm": "UZS", som: "UZS", sum: "UZS", "sum.": "UZS", uzs: "UZS", $: "USD", dollar: "USD", usd: "USD", rubl: "RUB", rub: "RUB", euro: "EUR", yevro: "EUR", eur: "EUR" };

const INCOME_WORDS = ["oylik", "maosh", "ish haqi", "avans", "daromad", "bonus", "tushdi", "keldi", "sotdim", "foyda", "stipendiya", "pensiya", "mukofot"];
const TASK_WORDS = ["eslat", "borish", "qilish", "uchrashuv", "qo'ng'iroq", "yozish", "olib kel", "to'lash", "kerak"];

const EXPENSE_CATS = {
  transport: ["taksi", "taxi", "yandex", "avtobus", "metro", "benzin", "yoqilg'i", "propan", "metan", "mashina", "parkovka"],
  food: ["tushlik", "nonushta", "kechki ovqat", "ovqat", "kafe", "restoran", "non", "go'sht", "bozor", "oziq", "choy", "kofe", "osh", "somsa", "lavash", "burger", "pitsa", "produkt", "supermarket", "korzinka", "makro"],
  home: ["ijara", "kvartira", "kommunal", "svet", "gaz", "suv", "elektr", "internet", "uy"],
  phone: ["telefon", "aloqa", "paynet", "mobil", "tarif"],
  shopping: ["kiyim", "oyoq kiyim", "poyabzal", "xarid", "sovg'a", "texnika"],
  health: ["dori", "apteka", "dorixona", "shifokor", "doktor", "klinika", "tish"],
  education: ["kurs", "kitob", "o'qish", "kontrakt", "repetitor", "maktab", "bog'cha"],
  fun: ["kino", "o'yin", "dam olish", "sayohat", "konsert", "obuna"],
  credit: ["kredit", "bo'lib to'lash", "nasiya to'lov"],
};
const INCOME_CATS = {
  salary: ["oylik", "maosh", "ish haqi", "avans"],
  business: ["sotdim", "savdo", "foyda", "buyurtma"],
  gift: ["sovg'a", "mukofot", "bonus"],
};

const WEEKDAYS = { dushanba: 1, seshanba: 2, chorshanba: 3, payshanba: 4, juma: 5, shanba: 6, yakshanba: 7 };
const STOP_PERSON = new Set(["bankka", "uyga", "ishga", "do'konga", "bozorga", "kafega", "maktabga", "bog'chaga", "kartaga", "kartadan", "bankdan", "uydan", "ishdan", "bozordan", "telefonga", "soatga", "ertaga", "kunga", "oyga"]);

function normalize(s) {
  return s.replace(/[ʻʼ’‘`´]/g, "'").replace(/\s+/g, " ").trim();
}

function has(text, words) {
  return words.some((w) => text.includes(w));
}

function pickCategory(text, map, fallback) {
  for (const [k, words] of Object.entries(map)) if (has(text, words)) return k;
  return fallback;
}

// --- Vaqt ---
function extractTime(lower, now) {
  let rest = lower;
  let day = null; // kun siljishi
  let hour = null, minute = 0, found = false, relativeMs = null;

  const rel = rest.match(/(\d+)\s*(daqiqa|minut|soat)(dan)?\s*keyin/);
  if (rel) {
    const n = parseInt(rel[1], 10);
    relativeMs = rel[2] === "soat" ? n * 3600e3 : n * 60e3;
    rest = rest.replace(rel[0], " ");
    found = true;
  }
  const dayWords = [["bugun", 0], ["ertaga", 1], ["indinga", 2], ["indin", 2]];
  for (const [w, d] of dayWords) {
    const re = new RegExp(`\\b${w}\\b`);
    if (re.test(rest)) { day = d; rest = rest.replace(re, " "); found = true; break; }
  }
  if (day === null) {
    for (const [w, wd] of Object.entries(WEEKDAYS)) {
      const re = new RegExp(`\\b${w}(ga|da|kuni)?\\b`);
      if (re.test(rest)) {
        const cur = ((now.getDay() + 6) % 7) + 1;
        let diff = (wd - cur + 7) % 7;
        if (diff === 0) diff = 7;
        day = diff; rest = rest.replace(re, " "); found = true; break;
      }
    }
  }
  let m = rest.match(/soat\s*(\d{1,2})(?:[:.](\d{2}))?\s*(da|ga|larda)?/);
  if (!m) m = rest.match(/\b(\d{1,2})[:](\d{2})\s*(da|ga)?/);
  if (m) {
    hour = parseInt(m[1], 10);
    minute = m[2] ? parseInt(m[2], 10) : 0;
    rest = rest.replace(m[0], " ");
    found = true;
  }
  if (!found) return { dueAt: null, rest: lower };
  if (relativeMs !== null) return { dueAt: now.getTime() + relativeMs, rest };

  const evening = /kechqurun|kechki|tushdan keyin/.test(rest);
  const morning = /ertalab/.test(rest);
  rest = rest.replace(/kechqurun|ertalab|tushdan keyin/g, " ");
  if (hour !== null && hour < 12 && (evening || (!morning && hour <= 7))) hour += 12;
  if (hour === null) hour = evening ? 19 : 9;

  const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() + (day ?? 0), hour, minute, 0, 0);
  if (day === null && d.getTime() <= now.getTime()) d.setDate(d.getDate() + 1);
  return { dueAt: d.getTime(), rest };
}

// --- Summa ---
function parseNumberToken(tok) {
  const m = tok.match(/^(\d+(?:[.,]\d+)*)([a-z'$.]*)$/);
  if (!m) return null;
  let raw = m[1];
  let value;
  if (/^\d{1,3}([.,]\d{3})+$/.test(raw)) value = parseFloat(raw.replace(/[.,]/g, "")); // 45.000 / 1,200,000
  else value = parseFloat(raw.replace(",", "."));
  return { value, suffix: m[2] || "", raw };
}

function extractAmount(text) {
  const toks = text.split(" ").filter(Boolean);
  let total = 0, current = 0, started = false, hadMult = false, currency = null;
  let startIdx = -1, endIdx = -1;
  for (let i = 0; i < toks.length; i++) {
    let t = toks[i].replace(/[,;!?]+$/, "");
    const num = parseNumberToken(t);
    if (num) {
      if (started && current > 0) break; // ikkinchi alohida son — to'xtaymiz
      if (!started) startIdx = i;
      started = true; current += num.value; endIdx = i;
      // "45 000" birinchi tokenda
      while (!num.suffix && /^\d{1,3}$/.test(num.raw) && i + 1 < toks.length && /^\d{3}$/.test(toks[i + 1])) {
        current = current * 1000 + parseInt(toks[i + 1], 10); i++; endIdx = i;
      }
      if (num.suffix) {
        const s = num.suffix.replace(/\.$/, "");
        if (MULT[s]) { total += (current || 1) * MULT[s]; current = 0; hadMult = true; }
        else if (CURRENCY[s]) { currency = CURRENCY[s]; break; }
      }
      continue;
    }
    const w = t.replace(/\.$/, "");
    if (UNITS[w] !== undefined) { if (!started) startIdx = i; started = true; current += UNITS[w]; endIdx = i; continue; }
    if (w === "yuz") { if (!started) startIdx = i; started = true; current = (current || 1) * 100; endIdx = i; continue; }
    if (w === "yarim" && started) { current += 0.5; endIdx = i; continue; }
    if (w === "yarim" && !started && i + 1 < toks.length && MULT[toks[i + 1]]) { startIdx = i; started = true; current = 0.5; endIdx = i; continue; }
    if (started && MULT[w]) { total += (current || 1) * MULT[w]; current = 0; hadMult = true; endIdx = i; continue; }
    if (started && CURRENCY[w]) { currency = CURRENCY[w]; endIdx = i; break; }
    if (!started && CURRENCY[w]) { currency = CURRENCY[w]; continue; } // "$ 50"
    if (started) break;
  }
  let amount = total + current;
  if (!started || amount <= 0) return { amount: null, currency, start: -1, end: -1, guessed: false };
  let guessed = false;
  if (!hadMult && (currency === null || currency === "UZS") && amount < 1000) { amount *= 1000; guessed = true; }
  return { amount: Math.round(amount * 100) / 100, currency, start: startIdx, end: endIdx, guessed };
}

// --- Shaxs ---
function extractPerson(original) {
  const toks = original.split(/\s+/);
  for (const raw of toks) {
    const t = raw.replace(/[,.!?;:]+$/, "");
    const low = t.toLowerCase();
    if (STOP_PERSON.has(low)) continue;
    const m = t.match(/^([A-ZА-ЯЎҚҒҲ][\p{L}']+?)(ga|ka|qa|dan|ning|ni)$/u);
    if (m && m[1].length >= 2) return { name: m[1], suffix: m[2] };
  }
  // kichik harfli ovoz matni uchun: "akmalga ... berdim"
  for (const raw of toks) {
    const low = raw.toLowerCase().replace(/[,.!?;:]+$/, "");
    if (STOP_PERSON.has(low)) continue;
    const m = low.match(/^([a-z']{3,}?)(ga|dan)$/);
    if (m && /berdim|oldim|qaytar|qarz/.test(original.toLowerCase())) {
      return { name: m[1][0].toUpperCase() + m[1].slice(1), suffix: m[2] };
    }
  }
  return null;
}

function capitalize(s) {
  s = s.replace(/\s+/g, " ").trim();
  return s ? s[0].toUpperCase() + s.slice(1) : s;
}

function parse(input, now = new Date()) {
  const original = normalize(input || "");
  const lower = original.toLowerCase();
  if (!lower) return { kind: "unknown" };

  const time = extractTime(lower, now);
  const amt = extractAmount(time.rest);
  let person = extractPerson(original);
  const repayWord = /qaytardi/.test(lower);
  if (!person && repayWord) {
    const first = lower.split(" ")[0];
    if (/^[a-z']{3,}$/.test(first) && !UNITS[first]) person = { name: first[0].toUpperCase() + first.slice(1), suffix: "" };
  }

  const isDebt = /qarz|nasiya/.test(lower) || repayWord || (person && /berdim|oldim/.test(lower));
  if (isDebt && amt.amount) {
    let direction = "gave", repay = false;
    if (/qaytardim/.test(lower)) { direction = "took"; repay = true; }
    else if (/qaytardi/.test(lower)) { direction = "gave"; repay = true; }
    else if (/oldim|qarz oldim|qarzga oldim/.test(lower) || person?.suffix === "dan") direction = "took";
    else if (/berdim|qarz berdim/.test(lower)) direction = "gave";
    return { kind: "debt", amount: amt.amount, currency: amt.currency, person: person?.name ?? null, direction, repay, dueAt: time.dueAt, note: original, guessed: amt.guessed };
  }

  if (time.dueAt !== null || (!amt.amount && (has(lower, TASK_WORDS) || lower.split(" ").length >= 2))) {
    let title = time.rest.replace(/\beslat(ib qo'y|ing|ib qo'ying|asan|)\b/g, " ");
    title = capitalize(title.replace(/\s(da|ga)\s/g, " "));
    return { kind: "task", title: title || capitalize(original), dueAt: time.dueAt, amount: amt.amount, note: original };
  }

  if (!amt.amount) return { kind: "unknown", note: original };

  if (has(lower, INCOME_WORDS)) {
    return { kind: "income", amount: amt.amount, currency: amt.currency, category: pickCategory(lower, INCOME_CATS, "other_income"), note: original, guessed: amt.guessed };
  }
  return { kind: "expense", amount: amt.amount, currency: amt.currency, category: pickCategory(lower, EXPENSE_CATS, "other"), note: original, guessed: amt.guessed };
}

module.exports = { parse, extractAmount, extractTime, extractPerson };

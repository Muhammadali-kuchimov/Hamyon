const test = require("node:test");
const assert = require("node:assert");
const { parse } = require("./parser");

// Dushanba, 2026-11-30 13:00
const NOW = new Date(2026, 10, 30, 13, 0, 0);
const p = (s) => parse(s, NOW);

test("xarajat: Taksi 15 ming so'm", () => {
  const r = p("Taksi 15 ming so'm");
  assert.equal(r.kind, "expense"); assert.equal(r.amount, 15000); assert.equal(r.category, "transport"); assert.equal(r.currency, "UZS");
});
test("xarajat: Tushlik 45 000", () => {
  const r = p("Tushlik 45 000");
  assert.equal(r.kind, "expense"); assert.equal(r.amount, 45000); assert.equal(r.category, "food");
});
test("xarajat: 45.000 va qo'shilgan suffiks", () => {
  assert.equal(p("Benzin 45.000").amount, 45000);
  assert.equal(p("non 8ming").amount, 8000);
  assert.equal(p("kofe 25k").amount, 25000);
});
test("so'z bilan: ikki yuz ellik ming", () => {
  assert.equal(p("bozor ikki yuz ellik ming").amount, 250000);
  assert.equal(p("ijara bir yarim million").amount, 1500000);
  assert.equal(p("15 ming 500 so'm choy").amount, 15500);
});
test("qisqa summa taxmini", () => {
  const r = p("taksi 15");
  assert.equal(r.amount, 15000); assert.equal(r.guessed, true);
});
test("daromad: Oylik 8 million", () => {
  const r = p("Oylik 8 million");
  assert.equal(r.kind, "income"); assert.equal(r.amount, 8e6); assert.equal(r.category, "salary");
});
test("dollar", () => {
  const r = p("kiyim 50 dollar");
  assert.equal(r.amount, 50); assert.equal(r.currency, "USD"); assert.equal(r.guessed, false);
});
test("qarz: Akmalga 500 ming berdim", () => {
  const r = p("Akmalga 500 ming berdim");
  assert.equal(r.kind, "debt"); assert.equal(r.person, "Akmal"); assert.equal(r.direction, "gave"); assert.equal(r.amount, 500000);
});
test("qarz: Sardordan 1 mln qarz oldim", () => {
  const r = p("Sardordan 1 mln qarz oldim");
  assert.equal(r.kind, "debt"); assert.equal(r.person, "Sardor"); assert.equal(r.direction, "took");
});
test("qarz qaytarish (kichik harf)", () => {
  const r = p("akmal 200 ming qaytardi");
  assert.equal(r.kind, "debt"); assert.equal(r.repay, true); assert.equal(r.direction, "gave");
});
test("vazifa: Ertaga soat 3 da bankka borish", () => {
  const r = p("Ertaga soat 3 da bankka borish");
  assert.equal(r.kind, "task");
  const d = new Date(r.dueAt);
  assert.equal(d.getDate(), 1); assert.equal(d.getMonth(), 11); assert.equal(d.getHours(), 15);
  assert.match(r.title, /^Bankka borish$/);
});
test("vazifa: 30 daqiqadan keyin onamga qo'ng'iroq", () => {
  const r = p("30 daqiqadan keyin onamga qo'ng'iroq qilish");
  assert.equal(r.kind, "task"); assert.equal(r.dueAt, NOW.getTime() + 30 * 60e3);
});
test("vazifa: juma kuni 18:30 uchrashuv", () => {
  const r = p("juma kuni 18:30 uchrashuv");
  const d = new Date(r.dueAt);
  assert.equal(d.getDay(), 5); assert.equal(d.getHours(), 18); assert.equal(d.getMinutes(), 30);
});
test("vazifa: soat 10 (o'tib ketgan) -> ertaga", () => {
  const d = new Date(p("soat 10 da hisobot yozish").dueAt);
  assert.equal(d.getDate(), 1); assert.equal(d.getHours(), 10);
});


const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const PROVIDERS = new Set(['click', 'payme']);
const PLANS = {
  premium_monthly: { days: 30, env: 'HAMYON_PREMIUM_MONTHLY_UZS', label: 'Premium · 1 oy' },
  premium_yearly: { days: 365, env: 'HAMYON_PREMIUM_YEARLY_UZS', label: 'Premium · 1 yil' },
};
function userId(token) { return crypto.createHash('sha256').update(token).digest('hex'); }
function stateFile() { return path.join(process.env.DATA_DIR || path.join(__dirname, 'data'), 'billing-state.json'); }
function readState() {
  try { return { orders: {}, payme: {}, subscriptions: {}, telegram: {}, linkCodes: {}, ...JSON.parse(fs.readFileSync(stateFile(), 'utf8')) }; }
  catch { return { orders: {}, payme: {}, subscriptions: {}, telegram: {}, linkCodes: {} }; }
}
function writeState(state) {
  const file = stateFile(); fs.mkdirSync(path.dirname(file), { recursive: true });
  const temp = file + '.tmp'; fs.writeFileSync(temp, JSON.stringify(state), { mode: 0o600 }); fs.renameSync(temp, file);
}
function safeEqual(a, b) {
  const x = Buffer.from(String(a || '').toLowerCase()), y = Buffer.from(String(b || '').toLowerCase());
  return x.length === y.length && crypto.timingSafeEqual(x, y);
}
function catalog() {
  return Object.entries(PLANS).map(([id, p]) => ({ id, title: p.label, days: p.days,
    priceUzs: Number(process.env[p.env] || 0), configured: Number(process.env[p.env] || 0) > 0 }));
}
function createOrder(token, planId, provider) {
  if (!PROVIDERS.has(provider)) throw Object.assign(new Error('provider_not_supported'), { status: 400 });
  const plan = PLANS[planId];
  if (!plan) throw Object.assign(new Error('plan_not_found'), { status: 400 });
  const amount = Number(process.env[plan.env] || 0);
  if (!Number.isSafeInteger(amount) || amount <= 0) throw Object.assign(new Error('plan_price_not_configured'), { status: 503 });
  if (provider === 'click' && (!process.env.CLICK_SERVICE_ID || !process.env.CLICK_MERCHANT_ID)) throw Object.assign(new Error('click_not_configured'), { status: 503 });
  if (provider === 'payme' && !process.env.PAYME_MERCHANT_ID) throw Object.assign(new Error('payme_not_configured'), { status: 503 });
  const state = readState(), id = crypto.randomUUID();
  const order = { id, userId: userId(token), planId, provider, amount, currency: 'UZS', days: plan.days,
    status: 'pending', createdAt: Date.now(), prepareId: null, providerTransactionId: null };
  state.orders[id] = order; writeState(state);
  let paymentUrl;
  if (provider === 'click') {
    const serviceId = process.env.CLICK_SERVICE_ID, merchantId = process.env.CLICK_MERCHANT_ID;
    if (!serviceId || !merchantId) throw Object.assign(new Error('click_not_configured'), { status: 503 });
    const u = new URL('https://my.click.uz/services/pay');
    u.searchParams.set('service_id', serviceId); u.searchParams.set('merchant_id', merchantId);
    u.searchParams.set('amount', String(amount)); u.searchParams.set('transaction_param', id);
    if (process.env.CLICK_RETURN_URL) u.searchParams.set('return_url', process.env.CLICK_RETURN_URL);
    paymentUrl = u.toString();
  } else {
    const merchantId = process.env.PAYME_MERCHANT_ID;
    if (!merchantId) throw Object.assign(new Error('payme_not_configured'), { status: 503 });
    const payload = Buffer.from(JSON.stringify({ m: merchantId, ac: { order_id: id }, a: amount * 100, l: 'uz' })).toString('base64');
    paymentUrl = 'https://checkout.paycom.uz/' + payload;
  }
  return { orderId: id, provider, amount, currency: 'UZS', planId, paymentUrl };
}
function clickSignature(body, secret) {
  const parts = [body.click_trans_id, body.service_id, secret, body.merchant_trans_id];
  if (String(body.action) === '1') parts.push(body.merchant_prepare_id);
  parts.push(body.amount, body.action, body.sign_time);
  return crypto.createHash('md5').update(parts.map(String).join('')).digest('hex');
}
function clickPrepare(body) {
  const service = process.env.CLICK_SERVICE_ID || '', secret = process.env.CLICK_SECRET_KEY || '';
  const fail = (error, note) => ({ click_trans_id: Number(body.click_trans_id) || 0,
    merchant_trans_id: String(body.merchant_trans_id || ''), merchant_prepare_id: 0, error, error_note: note });
  if (!secret || !service || String(body.service_id) !== service) return fail(-4, 'Service not found');
  if (!safeEqual(clickSignature(body, secret), body.sign_string)) return fail(-1, 'Invalid signature');
  const state = readState(), order = state.orders[String(body.merchant_trans_id)];
  if (!order || order.provider !== 'click') return fail(-5, 'Order not found');
  if (order.status !== 'pending') return fail(-9, 'Order is not payable');
  if (Number(body.amount) !== order.amount) return fail(-2, 'Incorrect amount');
  const prepareId = parseInt(order.id.replaceAll('-', '').slice(0, 12), 16) || Date.now();
  order.prepareId = prepareId; order.clickTransId = String(body.click_trans_id); writeState(state);
  return { click_trans_id: Number(body.click_trans_id), merchant_trans_id: order.id, merchant_prepare_id: prepareId, error: 0, error_note: 'Success' };
}
function rebuildSubscription(state, accountId) {
  const paid = Object.values(state.orders).filter(o => o.userId === accountId && o.status === 'paid').sort((a, b) => a.paidAt - b.paidAt);
  if (!paid.length) { delete state.subscriptions[accountId]; return; }
  let expiresAt = 0, source = paid[paid.length - 1].provider, lastOrderId = paid[paid.length - 1].id;
  for (const order of paid) { expiresAt = Math.max(expiresAt, order.paidAt) + order.days * 86400000; }
  state.subscriptions[accountId] = { plan: 'premium', source, expiresAt, lastOrderId, updatedAt: Date.now() };
}
function activateOrder(state, order, transactionId) {
  if (order.status === 'paid') return;
  order.status = 'paid'; order.providerTransactionId = String(transactionId); order.paidAt = Date.now();
  rebuildSubscription(state, order.userId);
}
function clickComplete(body) {
  const service = process.env.CLICK_SERVICE_ID || '', secret = process.env.CLICK_SECRET_KEY || '';
  const fail = (error, note) => ({ click_trans_id: Number(body.click_trans_id) || 0,
    merchant_trans_id: String(body.merchant_trans_id || ''), merchant_confirm_id: 0, error, error_note: note });
  if (!secret || !service || String(body.service_id) !== service) return fail(-4, 'Service not found');
  if (!safeEqual(clickSignature(body, secret), body.sign_string)) return fail(-1, 'Invalid signature');
  const state = readState(), order = state.orders[String(body.merchant_trans_id)];
  if (!order || order.provider !== 'click') return fail(-5, 'Order not found');
  if (Number(body.merchant_prepare_id) !== Number(order.prepareId)) return fail(-6, 'Prepare not found');
  if (order.status === 'paid') return { click_trans_id: Number(body.click_trans_id), merchant_trans_id: order.id, merchant_confirm_id: order.prepareId, error: 0, error_note: 'Already confirmed' };
  if (Number(body.error) !== 0) { order.status = 'cancelled'; writeState(state); return fail(-9, 'Payment cancelled'); }
  if (Number(body.amount) !== order.amount) return fail(-2, 'Incorrect amount');
  activateOrder(state, order, body.click_trans_id); writeState(state);
  return { click_trans_id: Number(body.click_trans_id), merchant_trans_id: order.id, merchant_confirm_id: order.prepareId, error: 0, error_note: 'Success' };
}
function paymeAuthorized(header) {
  const key = process.env.PAYME_KEY || '';
  return !!key && safeEqual(header, 'Basic ' + Buffer.from('Paycom:' + key).toString('base64'));
}
function paymeError(id, code, message, data) {
  return { jsonrpc: '2.0', id: id ?? null, error: { code, message: { uz: message, ru: message, en: message }, ...(data ? { data } : {}) } };
}
function paymeResult(id, result) { return { jsonrpc: '2.0', id: id ?? null, result }; }
function paymeRpc(body) {
  const id = body.id, p = body.params || {}, state = readState();
  const orderId = String(p.account?.order_id || ''), order = state.orders[orderId], amount = Number(p.amount);
  const notFound = () => paymeError(id, -31050, 'Transaction or order not found', 'order_id');
  const badAmount = () => paymeError(id, -31001, 'Incorrect amount', 'amount');
  if (body.method === 'CheckPerformTransaction') {
    if (!order || order.provider !== 'payme' || order.status !== 'pending') return paymeError(id, -31050, 'Order not found', 'order_id');
    if (amount !== order.amount * 100) return badAmount();
    return paymeResult(id, { allow: true });
  }
  if (body.method === 'CreateTransaction') {
    if (!order || order.provider !== 'payme') return notFound();
    if (amount !== order.amount * 100) return badAmount();
    const txId = String(p.id || ''), existing = state.payme[txId];
    if (existing) {
      if (existing.orderId !== orderId) return paymeError(id, -31099, 'Transaction conflict');
      return paymeResult(id, { create_time: existing.createTime, transaction: txId, state: existing.state });
    }
    if (order.status !== 'pending') return paymeError(id, -31050, 'Order is not payable');
    const tx = { id: txId, orderId, createTime: Date.now(), performTime: 0, cancelTime: 0, state: 1 };
    state.payme[txId] = tx; writeState(state);
    return paymeResult(id, { create_time: tx.createTime, transaction: txId, state: 1 });
  }
  if (body.method === 'PerformTransaction') {
    const tx = state.payme[String(p.id || '')];
    if (!tx) return notFound();
    if (tx.state === 2) return paymeResult(id, { transaction: tx.id, perform_time: tx.performTime, state: 2 });
    if (tx.state !== 1) return paymeError(id, -31008, 'Transaction cannot be performed');
    const target = state.orders[tx.orderId];
    if (!target || target.status !== 'pending') return paymeError(id, -31008, 'Order cannot be performed');
    tx.state = 2; tx.performTime = Date.now(); activateOrder(state, target, tx.id); writeState(state);
    return paymeResult(id, { transaction: tx.id, perform_time: tx.performTime, state: 2 });
  }
  if (body.method === 'CancelTransaction') {
    const tx = state.payme[String(p.id || '')];
    if (!tx) return notFound();
    if (tx.state < 0) return paymeResult(id, { transaction: tx.id, cancel_time: tx.cancelTime, state: tx.state });
    tx.state = tx.state === 2 ? -2 : -1; tx.cancelTime = Date.now();
    const target = state.orders[tx.orderId];
    if (target) { target.status = tx.state === -2 ? 'refunded' : 'cancelled'; if (tx.state === -2) rebuildSubscription(state, target.userId); }
    writeState(state);
    return paymeResult(id, { transaction: tx.id, cancel_time: tx.cancelTime, state: tx.state });
  }
  if (body.method === 'CheckTransaction') {
    const tx = state.payme[String(p.id || '')]; if (!tx) return notFound();
    return paymeResult(id, { create_time: tx.createTime, perform_time: tx.performTime, cancel_time: tx.cancelTime, transaction: tx.id, state: tx.state, reason: null });
  }
  if (body.method === 'GetStatement') {
    const from = Number(p.from) || 0, to = Number(p.to) || Date.now();
    const transactions = Object.values(state.payme).filter(t => t.createTime >= from && t.createTime <= to).map(t => ({
      id: t.id, time: t.createTime, amount: (state.orders[t.orderId]?.amount || 0) * 100,
      account: { order_id: t.orderId }, create_time: t.createTime, perform_time: t.performTime,
      cancel_time: t.cancelTime, transaction: t.id, state: t.state }));
    return paymeResult(id, { transactions });
  }
  return paymeError(id, -32601, 'Method not found');
}
function createTelegramLink(token, botUsername) {
  if (!botUsername) throw Object.assign(new Error('telegram_not_configured'), { status: 503 });
  const state = readState(), code = crypto.randomBytes(5).toString('hex');
  state.linkCodes[code] = { userId: userId(token), expiresAt: Date.now() + 600000 }; writeState(state);
  return { code, expiresInSeconds: 600, url: 'https://t.me/' + botUsername.replace(/^@/, '') + '?start=' + code };
}
function linkTelegramStart(text, chatId) {
  const match = String(text || '').match(/^\/start\s+([a-f0-9]{10})/i);
  if (!match) return { linked: false };
  const state = readState(), entry = state.linkCodes[match[1].toLowerCase()];
  if (!entry || entry.expiresAt < Date.now()) return { linked: false, expired: true };
  state.telegram[entry.userId] = { chatId: String(chatId), linkedAt: Date.now() };
  delete state.linkCodes[match[1].toLowerCase()]; writeState(state);
  return { linked: true, userId: entry.userId };
}
function getOrder(orderId) {
  const state = readState();
  return state.orders[String(orderId)] || Object.values(state.orders).find(o => o.providerTransactionId === String(orderId)) || null;
}
function getSubscription(token) {
  const value = readState().subscriptions[userId(token)];
  if (!value || value.expiresAt <= Date.now()) return { plan: 'free', active: false, expiresAt: null };
  return { plan: value.plan, active: true, source: value.source, expiresAt: value.expiresAt };
}
async function sendTelegramMessage(userHash, text) {
  const token = process.env.TELEGRAM_BOT_TOKEN; if (!token) return false;
  const link = readState().telegram[userHash]; if (!link) return false;
  const response = await fetch('https://api.telegram.org/bot' + token + '/sendMessage', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ chat_id: link.chatId, text }),
  });
  return response.ok;
}
module.exports = { catalog, createOrder, clickSignature, clickPrepare, clickComplete, paymeAuthorized, paymeRpc, createTelegramLink, linkTelegramStart, sendTelegramMessage, getOrder, getSubscription, userId };

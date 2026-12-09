
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const PROVIDERS = new Set(['click', 'payme']);
const PLANS = {
  premium_monthly: { days: 30, env: 'HAMYON_PREMIUM_MONTHLY_UZS', label: 'Premium · 1 oy' },
  premium_yearly: { days: 365, env: 'HAMYON_PREMIUM_YEARLY_UZS', label: 'Premium · 1 yil' },
};
function userId(token) { return crypto.createHash('sha256').update(token).digest('hex'); }
function appAccountTokenFromHash(hash) {
  const hex = hash.slice(0, 32).split('');
  hex[12] = '4';
  hex[16] = ((parseInt(hex[16], 16) & 3) | 8).toString(16);
  const raw = hex.join('');
  return raw.slice(0, 8) + '-' + raw.slice(8, 12) + '-' + raw.slice(12, 16) + '-' + raw.slice(16, 20) + '-' + raw.slice(20);
}
function appAccountToken(token) { return appAccountTokenFromHash(userId(token)); }
function storeAccountIdentifiers(token) {
  return { googlePlayAccountId: userId(token), appStoreAccountToken: appAccountToken(token) };
}
function stateFile() { return path.join(process.env.DATA_DIR || path.join(__dirname, 'data'), 'billing-state.json'); }
function readState() {
  try { return { orders: {}, payme: {}, subscriptions: {}, telegram: {}, linkCodes: {}, storeTransactions: {}, ...JSON.parse(fs.readFileSync(stateFile(), 'utf8')) }; }
  catch { return { orders: {}, payme: {}, subscriptions: {}, telegram: {}, linkCodes: {}, storeTransactions: {} }; }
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
  let orderExpiry = 0;
  for (const order of paid) orderExpiry = Math.max(orderExpiry, order.paidAt) + order.days * 86400000;
  const storeEntitlements = Object.values(state.storeTransactions).filter(item => item.userId === accountId && !item.revoked);
  const storeBest = storeEntitlements.reduce((best, item) => item.expiresAt > (best?.expiresAt || 0) ? item : best, null);
  const expiresAt = Math.max(orderExpiry, Number(storeBest?.expiresAt || 0));
  if (expiresAt <= Date.now()) { delete state.subscriptions[accountId]; return; }
  const source = storeBest && storeBest.expiresAt >= orderExpiry ? (storeBest.provider || 'app_store') : (paid[paid.length - 1]?.provider || 'payment');
  const lastOrderId = storeBest && storeBest.expiresAt >= orderExpiry ? storeBest.transactionId : paid[paid.length - 1]?.id;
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
    if (tx.state < 0) return paymeResult(id, { transaction: tx.id, cancel_time: tx.cancelTime, state: tx.state, reason: p.reason ?? null });
    tx.state = tx.state === 2 ? -2 : -1; tx.cancelTime = Date.now();
    const target = state.orders[tx.orderId];
    if (target) { target.status = tx.state === -2 ? 'refunded' : 'cancelled'; if (tx.state === -2) rebuildSubscription(state, target.userId); }
    writeState(state);
    return paymeResult(id, { transaction: tx.id, cancel_time: tx.cancelTime, state: tx.state, reason: p.reason ?? null });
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
      cancel_time: t.cancelTime, transaction: t.id, state: t.state, reason: null }));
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

function storeProductPlan(productId, provider) {
  const monthly = process.env[provider === 'google_play' ? 'GOOGLE_PLAY_MONTHLY_PRODUCT_ID' : 'APPLE_MONTHLY_PRODUCT_ID'] || 'uz.hamyon.premium.monthly';
  const yearly = process.env[provider === 'google_play' ? 'GOOGLE_PLAY_YEARLY_PRODUCT_ID' : 'APPLE_YEARLY_PRODUCT_ID'] || 'uz.hamyon.premium.yearly';
  if (productId === monthly) return { plan: 'premium_monthly', days: 30 };
  if (productId === yearly) return { plan: 'premium_yearly', days: 365 };
  return null;
}
function getSubscriptionById(state, accountId) {
  const value = state.subscriptions[accountId];
  if (!value || value.expiresAt <= Date.now()) return { plan: 'free', active: false, expiresAt: null };
  return { plan: value.plan, active: true, source: value.source, expiresAt: value.expiresAt };
}
function saveStoreEntitlement(state, accountId, provider, productId, transactionId, expiresAt, purchaseTokenHash, originalTransactionId = null) {
  const key = provider + ':' + transactionId;
  const existing = state.storeTransactions[key];
  if (existing && existing.userId !== accountId) throw Object.assign(new Error('purchase_already_linked'), { status: 409 });
  if (purchaseTokenHash) {
    const tokenOwner = Object.values(state.storeTransactions).find((item) => item.purchaseTokenHash === purchaseTokenHash && item.userId !== accountId);
    if (tokenOwner) throw Object.assign(new Error('purchase_token_already_linked'), { status: 409 });
  }
  state.storeTransactions[key] = { userId: accountId, provider, productId, transactionId, originalTransactionId, expiresAt, purchaseTokenHash, verifiedAt: Date.now() };
  rebuildSubscription(state, accountId);
  writeState(state);
  return getSubscriptionById(state, accountId);
}
async function verifyStorePurchase(token, body) {
  const provider = String(body.provider || ''), productId = String(body.productId || '');
  if (!['google_play', 'apple_app_store'].includes(provider)) throw Object.assign(new Error('store_provider_not_supported'), { status: 400 });
  const plan = storeProductPlan(productId, provider);
  if (!plan) throw Object.assign(new Error('store_product_not_allowed'), { status: 400 });
  const accountId = userId(token);
  if (provider === 'google_play') {
    if (!process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON || !body.purchaseToken) throw Object.assign(new Error('google_play_not_configured'), { status: 503 });
    const { google } = require('googleapis');
    const credentials = JSON.parse(process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON);
    const auth = new google.auth.GoogleAuth({ credentials, scopes: ['https://www.googleapis.com/auth/androidpublisher'] });
    const publisher = google.androidpublisher({ version: 'v3', auth });
    const packageName = process.env.GOOGLE_PLAY_PACKAGE_NAME || 'uz.hamyon';
    const response = await publisher.purchases.subscriptionsv2.get({ packageName, token: String(body.purchaseToken) });
    const purchase = response.data;
    const item = (purchase.lineItems || []).find((line) => line.productId === productId);
    const expiresAt = item?.expiryTime ? Date.parse(item.expiryTime) : 0;
    const validState = ['SUBSCRIPTION_STATE_ACTIVE', 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD', 'SUBSCRIPTION_STATE_CANCELED'].includes(purchase.subscriptionState);
    if (!item || !validState || !Number.isFinite(expiresAt) || expiresAt <= Date.now()) throw Object.assign(new Error('google_purchase_not_active'), { status: 402 });
    const externalId = purchase.externalAccountIdentifiers?.obfuscatedExternalAccountId;
    if (externalId && externalId !== accountId) throw Object.assign(new Error('google_account_mismatch'), { status: 403 });
    const tokenHash = crypto.createHash('sha256').update(String(body.purchaseToken)).digest('hex');
    return saveStoreEntitlement(readState(), accountId, provider, productId, String(purchase.latestOrderId || tokenHash), expiresAt, tokenHash);
  }
  if (!process.env.APPLE_ROOT_CERTIFICATES_BASE64 || !body.signedTransactionInfo || !process.env.APPLE_BUNDLE_ID) {
    throw Object.assign(new Error('apple_store_not_configured'), { status: 503 });
  }
  const { SignedDataVerifier, Environment } = require('@apple/app-store-server-library');
  const roots = JSON.parse(process.env.APPLE_ROOT_CERTIFICATES_BASE64).map((value) => Buffer.from(value, 'base64'));
  const env = process.env.APPLE_STORE_ENV === 'sandbox' ? Environment.SANDBOX : Environment.PRODUCTION;
  const appAppleId = process.env.APPLE_APP_ID ? Number(process.env.APPLE_APP_ID) : undefined;
  const verifier = new SignedDataVerifier(roots, true, env, process.env.APPLE_BUNDLE_ID, appAppleId);
  const transaction = await verifier.verifyAndDecodeTransaction(String(body.signedTransactionInfo));
  const expiresAt = Number(transaction.expiresDate || 0);
  if (transaction.productId !== productId || transaction.revocationDate || !Number.isFinite(expiresAt) || expiresAt <= Date.now()) {
    throw Object.assign(new Error('apple_purchase_not_active'), { status: 402 });
  }
  if (transaction.appAccountToken && transaction.appAccountToken !== appAccountToken(token)) throw Object.assign(new Error('apple_account_mismatch'), { status: 403 });
  const txId = String(transaction.transactionId || transaction.originalTransactionId || '');
  if (!txId) throw Object.assign(new Error('apple_transaction_id_missing'), { status: 400 });
  return saveStoreEntitlement(readState(), accountId, provider, productId, txId, expiresAt, null, String(transaction.originalTransactionId || ''));
}


async function processAppleNotification(body) {
  if (!process.env.APPLE_ROOT_CERTIFICATES_BASE64 || !process.env.APPLE_BUNDLE_ID) {
    throw Object.assign(new Error('apple_store_not_configured'), { status: 503 });
  }
  const { SignedDataVerifier, Environment } = require('@apple/app-store-server-library');
  const roots = JSON.parse(process.env.APPLE_ROOT_CERTIFICATES_BASE64).map((value) => Buffer.from(value, 'base64'));
  const env = process.env.APPLE_STORE_ENV === 'sandbox' ? Environment.SANDBOX : Environment.PRODUCTION;
  const appAppleId = process.env.APPLE_APP_ID ? Number(process.env.APPLE_APP_ID) : undefined;
  const verifier = new SignedDataVerifier(roots, true, env, process.env.APPLE_BUNDLE_ID, appAppleId);
  if (!body.signedPayload) throw Object.assign(new Error('apple_signed_payload_missing'), { status: 400 });
  const notification = await verifier.verifyAndDecodeNotification(String(body.signedPayload));
  const signedInfo = notification.data?.signedTransactionInfo;
  if (!signedInfo) return { received: true, ignored: true };
  const transaction = await verifier.verifyAndDecodeTransaction(String(signedInfo));
  const txId = String(transaction.transactionId || '');
  const originalId = String(transaction.originalTransactionId || '');
  const state = readState();
  const match = Object.values(state.storeTransactions).find((item) =>
    item.provider === 'apple_app_store' &&
    ((txId && item.transactionId === txId) || (originalId && item.originalTransactionId === originalId)));
  if (!match) return { received: true, ignored: true };
  if (transaction.appAccountToken && transaction.appAccountToken !== appAccountTokenFromHash(match.userId)) {
    throw Object.assign(new Error('apple_notification_account_mismatch'), { status: 403 });
  }
  const key = 'apple_app_store:' + (txId || originalId);
  const revoked = Boolean(transaction.revocationDate) ||
    ['REFUND', 'REVOKE'].includes(String(notification.notificationType || '').toUpperCase());
  state.storeTransactions[key] = {
    ...match, provider: 'apple_app_store', transactionId: txId || originalId,
    originalTransactionId: originalId || match.originalTransactionId,
    productId: String(transaction.productId || match.productId),
    expiresAt: Number(transaction.expiresDate || match.expiresAt),
    revoked, verifiedAt: Date.now(),
  };
  rebuildSubscription(state, match.userId);
  writeState(state);
  return { received: true, userId: match.userId, active: Boolean(state.subscriptions[match.userId]) };
}
async function processGooglePlayNotification(body, authorization) {
  if (!process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON ||
      !process.env.GOOGLE_PLAY_PUBSUB_AUDIENCE ||
      !process.env.GOOGLE_PLAY_PUBSUB_EMAIL) {
    throw Object.assign(new Error('google_play_notifications_not_configured'), { status: 503 });
  }
  const { google } = require('googleapis');
  const idToken = String(authorization || '').startsWith('Bearer ') ? String(authorization).slice(7) : '';
  if (!idToken) throw Object.assign(new Error('pubsub_auth_missing'), { status: 401 });
  const oauth = new google.auth.OAuth2();
  const ticket = await oauth.verifyIdToken({ idToken, audience: process.env.GOOGLE_PLAY_PUBSUB_AUDIENCE });
  const claims = ticket.getPayload() || {};
  if (claims.email !== process.env.GOOGLE_PLAY_PUBSUB_EMAIL || claims.email_verified !== true) {
    throw Object.assign(new Error('pubsub_auth_invalid'), { status: 403 });
  }
  const encoded = body.message?.data;
  if (!encoded) return { received: true, ignored: true };
  const event = JSON.parse(Buffer.from(String(encoded), 'base64').toString('utf8'));
  const notice = event.subscriptionNotification;
  if (!notice?.purchaseToken) return { received: true, ignored: true };
  const purchaseToken = String(notice.purchaseToken);
  const tokenHash = crypto.createHash('sha256').update(purchaseToken).digest('hex');
  const initialState = readState();
  const initialMatches = Object.values(initialState.storeTransactions).filter((item) =>
    item.provider === 'google_play' && item.purchaseTokenHash === tokenHash);
  if (!initialMatches.length) return { received: true, ignored: true };
  const credentials = JSON.parse(process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON);
  const auth = new google.auth.GoogleAuth({ credentials, scopes: ['https://www.googleapis.com/auth/androidpublisher'] });
  const publisher = google.androidpublisher({ version: 'v3', auth });
  const response = await publisher.purchases.subscriptionsv2.get({
    packageName: process.env.GOOGLE_PLAY_PACKAGE_NAME || 'uz.hamyon', token: purchaseToken,
  });
  const purchase = response.data;
  const externalId = purchase.externalAccountIdentifiers?.obfuscatedExternalAccountId;
  if (externalId && externalId !== initialMatches[0].userId) throw Object.assign(new Error('google_notification_account_mismatch'), { status: 403 });
  const state = readState();
  const matches = Object.values(state.storeTransactions).filter((item) => item.provider === 'google_play' && item.purchaseTokenHash === tokenHash);
  if (!matches.length) return { received: true, ignored: true };
  const stateValue = String(purchase.subscriptionState || '');
  const revoked = ['SUBSCRIPTION_STATE_EXPIRED', 'SUBSCRIPTION_STATE_REVOKED', 'SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED'].includes(stateValue);
  for (const item of matches) {
    const line = (purchase.lineItems || []).find((candidate) => candidate.productId === item.productId);
    const expiry = line?.expiryTime ? Date.parse(line.expiryTime) : 0;
    item.revoked = revoked || !Number.isFinite(expiry) || expiry <= Date.now();
    if (Number.isFinite(expiry) && expiry > 0) item.expiresAt = expiry;
    item.verifiedAt = Date.now();
  }
  rebuildSubscription(state, matches[0].userId);
  writeState(state);
  return { received: true, userId: matches[0].userId, active: Boolean(state.subscriptions[matches[0].userId]) };
}

function getOrder(orderId) {
  const state = readState();
  return state.orders[String(orderId)] || Object.values(state.orders).find(o => o.providerTransactionId === String(orderId)) || null;
}
function getSubscription(token) { return getSubscriptionById(readState(), userId(token)); }
async function sendTelegramMessage(userHash, text) {
  const token = process.env.TELEGRAM_BOT_TOKEN; if (!token) return false;
  const link = readState().telegram[userHash]; if (!link) return false;
  const response = await fetch('https://api.telegram.org/bot' + token + '/sendMessage', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ chat_id: link.chatId, text }),
  });
  return response.ok;
}
module.exports = { catalog, createOrder, clickSignature, clickPrepare, clickComplete, paymeAuthorized, paymeRpc, createTelegramLink, linkTelegramStart, sendTelegramMessage, getOrder, getSubscription, verifyStorePurchase, storeAccountIdentifiers, processAppleNotification, processGooglePlayNotification, userId };

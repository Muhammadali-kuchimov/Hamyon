
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
process.env.DATA_DIR = fs.mkdtempSync(path.join(os.tmpdir(), 'hamyon-billing-'));
process.env.HAMYON_PREMIUM_MONTHLY_UZS = '25000';
process.env.HAMYON_PREMIUM_YEARLY_UZS = '250000';
process.env.CLICK_SERVICE_ID = '12345';
process.env.CLICK_MERCHANT_ID = '54321';
process.env.CLICK_SECRET_KEY = 'click-test-secret';
process.env.PAYME_MERCHANT_ID = 'payme-merchant';
process.env.PAYME_KEY = 'payme-test-key';
const billing = require('./billing');
const token = 'user-token-for-billing-tests-123456';

test('catalog reports configured prices without secrets', () => {
  const plans = billing.catalog();
  assert.equal(plans.length, 2);
  assert.equal(plans[0].priceUzs, 25000);
  assert.equal(JSON.stringify(plans).includes('secret'), false);
});

test('Click prepare/complete validates signature and activates once', () => {
  const order = billing.createOrder(token, 'premium_monthly', 'click');
  const base = {
    click_trans_id: '991122', service_id: '12345', merchant_trans_id: order.orderId,
    amount: '25000.00', sign_time: '2026-12-10 10:00:00', action: '0',
  };
  const prepare = billing.clickPrepare({ ...base, sign_string: billing.clickSignature(base, process.env.CLICK_SECRET_KEY) });
  assert.equal(prepare.error, 0);
  const complete = { ...base, action: '1', merchant_prepare_id: String(prepare.merchant_prepare_id), error: '0' };
  complete.sign_string = billing.clickSignature(complete, process.env.CLICK_SECRET_KEY);
  const result = billing.clickComplete(complete);
  assert.equal(result.error, 0);
  assert.equal(billing.getSubscription(token).active, true);
  assert.equal(billing.clickComplete(complete).error, 0);
});

test('Click rejects forged signatures', () => {
  const result = billing.clickPrepare({
    click_trans_id: '1', service_id: '12345', merchant_trans_id: 'unknown',
    amount: '25000.00', action: '0', sign_time: 'now', sign_string: 'forged',
  });
  assert.equal(result.error, -1);
});

test('Payme JSON-RPC transaction is idempotent and activates subscription', () => {
  const payToken = 'another-user-token-for-payme-test-12345';
  const order = billing.createOrder(payToken, 'premium_monthly', 'payme');
  const create = billing.paymeRpc({
    id: 1, method: 'CreateTransaction',
    params: { id: 'payme-tx-1', time: Date.now(), amount: 2500000, account: { order_id: order.orderId } },
  });
  assert.equal(create.result.state, 1);
  assert.equal(billing.paymeRpc({ id: 2, method: 'PerformTransaction', params: { id: 'payme-tx-1' } }).result.state, 2);
  assert.equal(billing.paymeRpc({ id: 3, method: 'PerformTransaction', params: { id: 'payme-tx-1' } }).result.state, 2);
  assert.equal(billing.getSubscription(payToken).active, true);
});

test('Payme requires merchant Basic authentication', () => {
  const expected = 'Basic ' + Buffer.from('Paycom:payme-test-key').toString('base64');
  assert.equal(billing.paymeAuthorized(expected), true);
  assert.equal(billing.paymeAuthorized('Basic invalid'), false);
});

test('Telegram account link code is one-time', () => {
  const link = billing.createTelegramLink(token, '@hamyon_test_bot');
  assert.match(link.url, /^https:\/\/t\.me\/hamyon_test_bot\?start=/);
  const first = billing.linkTelegramStart('/start ' + link.code, 777001);
  assert.equal(first.linked, true);
  const second = billing.linkTelegramStart('/start ' + link.code, 777001);
  assert.equal(second.linked, false);
});

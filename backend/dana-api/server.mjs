import 'dotenv/config';
import crypto from 'node:crypto';
import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { createClient } from '@supabase/supabase-js';
import { Dana } from 'dana-node';
import { WebhookParser } from 'dana-node/webhook/v1';

// PAYMENT_MODE=mock: simulasi lokal/akademik tanpa memanggil DANA atau memindahkan uang.
// PAYMENT_MODE=dana: memakai DANA Widget Non-Binding dan webhook DANA sesungguhnya.
const PAYMENT_MODE = (process.env.PAYMENT_MODE || 'mock').trim().toLowerCase();
if (!['mock', 'dana'].includes(PAYMENT_MODE)) {
  throw new Error('PAYMENT_MODE hanya boleh bernilai "mock" atau "dana".');
}

const BASE_REQUIRED = [
  'SUPABASE_URL',
  'SUPABASE_ANON_KEY',
  'SUPABASE_SERVICE_ROLE_KEY',
  'PUBLIC_BASE_URL',
];
const DANA_REQUIRED = [
  'DANA_PARTNER_ID',
  'DANA_MERCHANT_ID',
  'DANA_PRIVATE_KEY',
  'DANA_WEBHOOK_PUBLIC_KEY',
  'DANA_ORIGIN',
  'DANA_MCC',
  'DANA_GOODS_CATEGORY',
  'FRONTEND_RETURN_URL',
];

for (const name of BASE_REQUIRED) {
  if (!String(process.env[name] || '').trim()) {
    throw new Error(`Environment variable ${name} belum diisi.`);
  }
}
if (PAYMENT_MODE === 'dana') {
  for (const name of DANA_REQUIRED) {
    if (!String(process.env[name] || '').trim()) {
      throw new Error(`PAYMENT_MODE=dana membutuhkan environment variable ${name}.`);
    }
  }
}
if (PAYMENT_MODE === 'mock' && process.env.NODE_ENV === 'production' && process.env.ALLOW_MOCK_PAYMENT_IN_PRODUCTION !== 'true') {
  throw new Error('Mode mock diblokir di production. Set PAYMENT_MODE=dana atau gunakan environment development.');
}

const PORT = Number(process.env.PORT || 8080);
const ADMIN_FEE = Number(process.env.DANA_ADMIN_FEE || 2500);
if (!Number.isSafeInteger(ADMIN_FEE) || ADMIN_FEE < 0) {
  throw new Error('DANA_ADMIN_FEE harus berupa bilangan bulat >= 0.');
}
const PUBLIC_BASE_URL = normalizeBaseUrl(process.env.PUBLIC_BASE_URL, 'PUBLIC_BASE_URL');
const FRONTEND_RETURN_URL = String(process.env.FRONTEND_RETURN_URL || '').trim();
const NOTIFY_URL = `${PUBLIC_BASE_URL}/v1.0/debit/notify`;
const allowedOrigins = (process.env.CORS_ORIGINS || '')
  .split(',')
  .map((value) => value.trim())
  .filter(Boolean);

function normalizeBaseUrl(value, variableName) {
  let parsed;
  try {
    parsed = new URL(String(value || '').trim());
  } catch {
    throw new Error(`${variableName} harus berupa URL yang valid.`);
  }
  if (!['http:', 'https:'].includes(parsed.protocol)) {
    throw new Error(`${variableName} harus memakai HTTP atau HTTPS.`);
  }
  return parsed.toString().replace(/\/$/, '');
}

function normalizePem(value) {
  return String(value || '').trim().replace(/\\n/g, '\n');
}

function validateReturnUrl(value, required = false) {
  if (!value && !required) return '';
  try {
    const url = new URL(value);
    if (!['http:', 'https:'].includes(url.protocol)) throw new Error();
    return url.toString();
  } catch {
    throw new Error('FRONTEND_RETURN_URL harus berupa URL HTTP/HTTPS yang valid.');
  }
}
validateReturnUrl(FRONTEND_RETURN_URL, PAYMENT_MODE === 'dana');

const admin = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

let widgetApi = null;
let webhookParser = null;
if (PAYMENT_MODE === 'dana') {
  const dana = new Dana({
    partnerId: process.env.DANA_PARTNER_ID.trim(),
    privateKey: normalizePem(process.env.DANA_PRIVATE_KEY),
    origin: process.env.DANA_ORIGIN.trim(),
    env: (process.env.DANA_ENV || 'sandbox').trim().toLowerCase(),
  });
  widgetApi = dana.widgetApi;
  webhookParser = new WebhookParser(normalizePem(process.env.DANA_WEBHOOK_PUBLIC_KEY));
}

const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1);
app.use(helmet());

app.use(cors({
  origin(origin, callback) {
    // Izinkan request tanpa Origin (curl dan server-to-server).
    if (!origin) {
      return callback(null, true);
    }

    // Izinkan origin yang terdaftar di .env.
    if (allowedOrigins.includes(origin)) {
      return callback(null, true);
    }

    // Flutter Web localhost dengan port dinamis,
    // hanya di lingkungan development.
    const isLocalFlutterOrigin =
      process.env.NODE_ENV !== 'production' &&
      /^http:\/\/(localhost|127\.0\.0\.1):\d+$/.test(origin);

    if (isLocalFlutterOrigin) {
      return callback(null, true);
    }

    return callback(new Error('Origin tidak diizinkan.'));
  },
  credentials: true,
}));


// Finish Notify harus dibaca sebagai raw bytes sebelum JSON middleware karena signature
// DANA diverifikasi terhadap body asli.
app.use('/v1.0/debit/notify', express.raw({ type: 'application/json', limit: '1mb' }));
app.use(express.json({ limit: '32kb' }));
app.use(express.urlencoded({ extended: false, limit: '16kb' }));

function jakartaTimestamp(date) {
  const parts = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Asia/Jakarta',
    year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', second: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(date);
  const values = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return `${values.year}-${values.month}-${values.day}T${values.hour}:${values.minute}:${values.second}+07:00`;
}

function asMoney(value) {
  const amount = Number(value);
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    throw new Error('Nominal pembayaran tidak valid.');
  }
  return amount.toFixed(2);
}

function rupiah(value) {
  return `Rp${new Intl.NumberFormat('id-ID').format(Number(value) || 0)}`;
}

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (character) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[character]);
}

function publicError(res, status, message) {
  return res.status(status).json({ error: message, mode: PAYMENT_MODE });
}

function htmlPage({ title, heading, message, details = '', actionHtml = '' }) {
  return `<!doctype html>
<html lang="id">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escapeHtml(title)}</title>
</head>
<body>
<main>
  <p><strong>VOCA-TECHXPO · ${PAYMENT_MODE === 'mock' ? 'MODE SIMULASI' : 'DANA'}</strong></p>
  <h1>${escapeHtml(heading)}</h1>
  <p>${escapeHtml(message)}</p>
  ${details}
  ${actionHtml}
</main>
</body>
</html>`;
}

function appendReturnParams(bookingId, status, provider) {
  if (!FRONTEND_RETURN_URL) return null;
  try {
    const url = new URL(FRONTEND_RETURN_URL);
    if (bookingId) url.searchParams.set('bookingId', bookingId);
    url.searchParams.set('paymentMode', PAYMENT_MODE);
    url.searchParams.set('paymentStatus', status);
    url.searchParams.set('paymentProvider', provider);
    return url.toString();
  } catch {
    return null;
  }
}

async function getAuthenticatedUser(req) {
  const authorization = req.headers.authorization || '';
  const token = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) return null;
  const authClient = createClient(process.env.SUPABASE_URL, process.env.SUPABASE_ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await authClient.auth.getUser(token);
  if (error || !data.user) return null;
  return data.user;
}

async function getOwnedPendingBooking(bookingId, userId) {
  const { data: booking, error } = await admin
    .from('event_bookings')
    .select('id,client_id,organizer_id,event_id,item_code,item_type,booking_status,payment_status,amount,client_name')
    .eq('id', bookingId)
    .eq('client_id', userId)
    .maybeSingle();
  if (error) throw error;
  if (!booking) return { error: { status: 404, message: 'Pesanan tidak ditemukan atau bukan milik akun ini.' } };
  if (String(booking.booking_status || '').toLowerCase() !== 'pending') {
    return { error: { status: 409, message: 'Pesanan tidak lagi menunggu pembayaran/persetujuan.' } };
  }
  if (['approved', 'paid', 'success'].includes(String(booking.payment_status || '').toLowerCase())) {
    return { error: { status: 409, message: 'Pembayaran pesanan ini sudah terverifikasi.' } };
  }
  const subtotal = Number(booking.amount);
  if (!Number.isSafeInteger(subtotal) || subtotal < 0) {
    return { error: { status: 400, message: 'Nominal pesanan di database tidak valid.' } };
  }
  const total = subtotal + ADMIN_FEE;
  if (!Number.isSafeInteger(total) || total <= 0) {
    return { error: { status: 400, message: 'Total pembayaran tidak valid.' } };
  }
  return { booking, total };
}

async function getActiveTransaction(bookingId) {
  const { data, error } = await admin
    .from('payment_transactions')
    .select('*')
    .eq('booking_id', bookingId)
    .in('status', ['CREATING', 'UNKNOWN', 'PENDING'])
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  if (error) throw error;
  return data;
}

async function createTransactionRow({ bookingId, clientId, provider, total, expiresAt }) {
  const partnerReferenceNo = `${provider === 'MOCK' ? 'VM' : 'VX'}${Date.now()}${crypto.randomBytes(8).toString('hex').toUpperCase()}`;
  const { data, error } = await admin
    .from('payment_transactions')
    .insert({
      booking_id: bookingId,
      client_id: clientId,
      provider,
      partner_reference_no: partnerReferenceNo,
      amount: total,
      status: 'CREATING',
      expires_at: expiresAt.toISOString(),
    })
    .select('*')
    .single();
  if (error) {
    // Jika dua kali klik terjadi bersamaan, gunakan transaksi aktif yang lebih dulu dibuat.
    const existing = await getActiveTransaction(bookingId);
    if (existing) return existing;
    throw error;
  }
  return data;
}

function mockCheckoutSignature(transactionId, expiresAt) {
  const expirySeconds = Math.floor(new Date(expiresAt).getTime() / 1000);
  return crypto
    .createHmac('sha256', process.env.SUPABASE_SERVICE_ROLE_KEY)
    .update(`voca-mock-checkout:${transactionId}:${expirySeconds}`)
    .digest('hex');
}

function verifyMockCheckoutSignature(transactionId, expiresAt, receivedToken) {
  if (!/^[a-f0-9]{64}$/i.test(String(receivedToken || ''))) return false;
  const expected = Buffer.from(mockCheckoutSignature(transactionId, expiresAt), 'hex');
  const received = Buffer.from(String(receivedToken), 'hex');
  return expected.length === received.length && crypto.timingSafeEqual(expected, received);
}

function mockCheckoutUrl(transaction) {
  const token = mockCheckoutSignature(transaction.id, transaction.expires_at);
  const url = new URL(`${PUBLIC_BASE_URL}/mock-checkout/${encodeURIComponent(transaction.id)}`);
  url.searchParams.set('token', token);
  return url.toString();
}

async function createMockPayment({ booking, total, res }) {
  let transaction = await getActiveTransaction(booking.id);
  if (transaction && transaction.provider !== 'MOCK') {
    return publicError(res, 409, 'Masih ada transaksi aktif dari provider lain. Selesaikan atau tunggu transaksi tersebut kedaluwarsa.');
  }

  if (transaction?.expires_at && new Date(transaction.expires_at).getTime() <= Date.now()) {
    await admin.from('payment_transactions')
      .update({ status: 'EXPIRED', updated_at: new Date().toISOString() })
      .eq('id', transaction.id);
    transaction = null;
  }

  if (transaction?.status === 'PENDING' && transaction.web_redirect_url) {
    return res.json({
      mode: 'mock', provider: 'MOCK', simulated: true, status: 'PENDING',
      webRedirectUrl: transaction.web_redirect_url,
      partnerReferenceNo: transaction.partner_reference_no,
      amount: transaction.amount,
    });
  }

  const expiresAt = transaction?.expires_at
    ? new Date(transaction.expires_at)
    : new Date(Date.now() + 15 * 60 * 1000);
  if (!transaction) {
    transaction = await createTransactionRow({
      bookingId: booking.id,
      clientId: booking.client_id,
      provider: 'MOCK',
      total,
      expiresAt,
    });
    if (transaction.provider !== 'MOCK') {
      return publicError(res, 409, 'Transaksi aktif lain sedang diproses. Silakan coba kembali setelah statusnya jelas.');
    }
  }

  if (transaction.status === 'PENDING' && transaction.web_redirect_url) {
    return res.json({
      mode: 'mock', provider: 'MOCK', simulated: true, status: 'PENDING',
      webRedirectUrl: transaction.web_redirect_url,
      partnerReferenceNo: transaction.partner_reference_no,
      amount: transaction.amount,
    });
  }

  const checkoutUrl = mockCheckoutUrl(transaction);
  const { data: updated, error } = await admin
    .from('payment_transactions')
    .update({
      provider: 'MOCK',
      amount: total,
      status: 'PENDING',
      web_redirect_url: checkoutUrl,
      updated_at: new Date().toISOString(),
    })
    .eq('id', transaction.id)
    .select('*')
    .single();
  if (error) throw error;

  return res.json({
    mode: 'mock', provider: 'MOCK', simulated: true, status: 'PENDING',
    webRedirectUrl: updated.web_redirect_url,
    partnerReferenceNo: updated.partner_reference_no,
    amount: updated.amount,
  });
}

async function createDanaPayment({ booking, total, platform, res }) {
  let transaction = await getActiveTransaction(booking.id);
  if (transaction && transaction.provider !== 'DANA') {
    return publicError(res, 409, 'Masih ada transaksi simulasi aktif. Selesaikan atau tunggu transaksi tersebut kedaluwarsa sebelum memilih DANA.');
  }

  if (transaction?.expires_at && new Date(transaction.expires_at).getTime() <= Date.now()) {
    await admin.from('payment_transactions')
      .update({ status: 'EXPIRED', updated_at: new Date().toISOString() })
      .eq('id', transaction.id);
    transaction = null;
  }

  if (transaction?.status === 'PENDING' && transaction.web_redirect_url) {
    return res.json({
      mode: 'dana', provider: 'DANA', simulated: false, status: 'PENDING',
      webRedirectUrl: transaction.web_redirect_url,
      partnerReferenceNo: transaction.partner_reference_no,
      amount: transaction.amount,
    });
  }

  const expiresAt = transaction?.expires_at
    ? new Date(transaction.expires_at)
    : new Date(Date.now() + 15 * 60 * 1000);
  if (!transaction) {
    transaction = await createTransactionRow({
      bookingId: booking.id,
      clientId: booking.client_id,
      provider: 'DANA',
      total,
      expiresAt,
    });
    if (transaction.provider !== 'DANA') {
      return publicError(res, 409, 'Transaksi aktif lain sedang diproses. Silakan coba kembali setelah statusnya jelas.');
    }
  }

  const { data: event, error: eventError } = await admin
    .from('booth_events')
    .select('event_name')
    .eq('id', booking.event_id)
    .maybeSingle();
  if (eventError) throw eventError;

  const eventName = String(event?.event_name || 'Event VOCA-TECHXPO').slice(0, 64);
  const itemCode = String(booking.item_code || 'POSISI').slice(0, 64);
  const totalString = asMoney(total);
  const returnUrl = new URL(FRONTEND_RETURN_URL);
  returnUrl.searchParams.set('bookingId', booking.id);
  returnUrl.searchParams.set('paymentMode', 'dana');
  const request = {
    partnerReferenceNo: String(transaction.partner_reference_no),
    merchantId: process.env.DANA_MERCHANT_ID.trim(),
    amount: { value: totalString, currency: 'IDR' },
    validUpTo: jakartaTimestamp(expiresAt),
    urlParams: [
      { url: returnUrl.toString(), type: 'PAY_RETURN', isDeeplink: 'Y' },
      { url: NOTIFY_URL, type: 'NOTIFICATION', isDeeplink: 'N' },
    ],
    additionalInfo: {
      order: {
        orderTitle: `VOCA-TechXpo ${itemCode}`.slice(0, 64),
        goods: [{
          category: process.env.DANA_GOODS_CATEGORY.trim(),
          price: { value: totalString, currency: 'IDR' },
          merchantGoodsId: itemCode,
          description: `${eventName} - ${itemCode}`.slice(0, 1024),
          quantity: '1',
        }],
      },
      mcc: process.env.DANA_MCC.trim(),
      envInfo: { sourcePlatform: 'IPG', terminalType: platform },
      productCode: '51051000100000000001',
      supportDeepLinkCheckoutUrl: 'true',
    },
  };

  try {
    const danaResult = await widgetApi.widgetPayment(request);
    if (String(danaResult?.responseCode || '') !== '2005400' || !danaResult?.webRedirectUrl) {
      await admin.from('payment_transactions')
        .update({ status: 'FAILED', updated_at: new Date().toISOString() })
        .eq('id', transaction.id);
      return publicError(res, 502, `DANA belum menerima permintaan pembayaran (${danaResult?.responseCode || 'tanpa kode'}).`);
    }
    const redirect = new URL(danaResult.webRedirectUrl);
    if (redirect.protocol !== 'https:') {
      throw new Error('DANA mengembalikan redirect URL yang bukan HTTPS.');
    }
    const { data: updated, error: updateError } = await admin
      .from('payment_transactions')
      .update({
        provider: 'DANA',
        dana_reference_no: danaResult.referenceNo || null,
        web_redirect_url: danaResult.webRedirectUrl,
        status: 'PENDING',
        updated_at: new Date().toISOString(),
      })
      .eq('id', transaction.id)
      .select('*')
      .single();
    if (updateError) throw updateError;
    return res.json({
      mode: 'dana', provider: 'DANA', simulated: false, status: 'PENDING',
      webRedirectUrl: updated.web_redirect_url,
      partnerReferenceNo: updated.partner_reference_no,
      amount: updated.amount,
    });
  } catch (error) {
    // UNKNOWN dipertahankan agar retry memakai partnerReferenceNo yang sama.
    await admin.from('payment_transactions')
      .update({ status: 'UNKNOWN', updated_at: new Date().toISOString() })
      .eq('id', transaction.id);
    throw error;
  }
}

function getPaymentRequestBody(req) {
  const body = req.body;

  if (body && typeof body === 'object' && !Buffer.isBuffer(body)) {
    return body;
  }

  if (Buffer.isBuffer(body)) {
    try {
      return JSON.parse(body.toString('utf8'));
    } catch {
      return {};
    }
  }

  if (typeof body === 'string') {
    try {
      return JSON.parse(body);
    } catch {
      return {};
    }
  }

  return {};
}

async function createPaymentHandler(req, res) {
  try {
    const user = await getAuthenticatedUser(req);
    if (!user) return publicError(res, 401, 'Sesi login tidak valid. Silakan login kembali.');

    // Normalisasi body membantu kompatibilitas Express dan Netlify Functions.
    const requestBody = getPaymentRequestBody(req);
    const bookingId = String(
      requestBody.bookingId || requestBody.booking_id || ''
    ).trim();
    const platform = String(requestBody.platform || 'APP').toUpperCase() === 'WEB'
      ? 'WEB'
      : 'APP';

    if (!bookingId) {
      return publicError(res, 400, 'bookingId wajib diisi. Kirim bookingId pada JSON request body.');
    }

    const owned = await getOwnedPendingBooking(bookingId, user.id);
    if (owned.error) return publicError(res, owned.error.status, owned.error.message);

    if (PAYMENT_MODE === 'mock') {
      return await createMockPayment({ booking: owned.booking, total: owned.total, res });
    }
    return await createDanaPayment({ booking: owned.booking, total: owned.total, platform, res });
  } catch (error) {
    console.error(`Create ${PAYMENT_MODE} payment failed:`, error?.message || error);
    return publicError(res, 500, `Server gagal menyiapkan pembayaran ${PAYMENT_MODE}. Periksa konfigurasi backend dan log server.`);
  }
}

// Endpoint lama tetap didukung agar DanaPaymentService Flutter yang sudah ada tidak perlu diubah.
app.post('/api/payments/dana/create', createPaymentHandler);
// Endpoint netral untuk pemanggilan baru.
app.post('/api/payments/create', createPaymentHandler);
app.get('/api/payments/mode', (_req, res) => res.json({
  mode: PAYMENT_MODE,
  simulated: PAYMENT_MODE === 'mock',
  label: PAYMENT_MODE === 'mock' ? 'MOCK PAYMENT — SIMULASI' : 'DANA SANDBOX/PRODUCTION',
}));

app.get('/health', (_req, res) => res.json({ status: 'ok', paymentMode: PAYMENT_MODE }));

// Halaman checkout simulasi. Token bertanda tangan, berlaku sampai expires_at transaksi.
app.get('/mock-checkout/:transactionId', async (req, res) => {
  if (PAYMENT_MODE !== 'mock') return publicError(res, 404, 'Mock checkout tidak aktif.');
  try {
    const transactionId = String(req.params.transactionId || '');
    const { data: transaction, error } = await admin
      .from('payment_transactions')
      .select('*')
      .eq('id', transactionId)
      .eq('provider', 'MOCK')
      .maybeSingle();
    if (error) throw error;
    if (!transaction) return res.status(404).send(htmlPage({ title: 'Transaksi tidak ditemukan', heading: 'Transaksi tidak ditemukan', message: 'Tautan simulasi tidak valid atau transaksi tidak tersedia.' }));

    const token = String(req.query.token || '');
    if (!verifyMockCheckoutSignature(transaction.id, transaction.expires_at, token)) {
      return res.status(403).send(htmlPage({ title: 'Tautan tidak valid', heading: 'Tautan simulasi tidak valid', message: 'Buka ulang checkout dari aplikasi VOCA-TechXpo.' }));
    }
    if (transaction.status === 'PAID') {
      return res.send(htmlPage({
        title: 'Simulasi selesai', heading: 'Pembayaran simulasi sudah selesai',
        message: 'Status ini berasal dari MOCK Payment. Tidak ada uang sungguhan yang diproses.',
        details: `<p>Referensi: <strong>${escapeHtml(transaction.partner_reference_no)}</strong></p>`,
        actionHtml: backToAppHtml(transaction.booking_id, 'success', 'MOCK'),
      }));
    }
    if (transaction.status !== 'PENDING' || !transaction.expires_at || new Date(transaction.expires_at).getTime() <= Date.now()) {
      if (transaction.status === 'PENDING') {
        await admin.from('payment_transactions')
          .update({ status: 'EXPIRED', updated_at: new Date().toISOString() })
          .eq('id', transaction.id);
      }
      return res.status(410).send(htmlPage({ title: 'Checkout kedaluwarsa', heading: 'Waktu simulasi berakhir', message: 'Kembali ke VOCA-TechXpo dan buat ulang checkout.' }));
    }

    const amount = rupiah(transaction.amount);
    const details = `<ul><li>Nominal simulasi: <strong>${escapeHtml(amount)}</strong></li><li>Referensi: <strong>${escapeHtml(transaction.partner_reference_no)}</strong></li><li>Batas waktu: <strong>${escapeHtml(new Date(transaction.expires_at).toLocaleString('id-ID', { timeZone: 'Asia/Jakarta' }))}</strong></li></ul>`;
    const actionHtml = `<form method="post" action="/api/payments/mock/complete">
      <input type="hidden" name="transactionId" value="${escapeHtml(transaction.id)}">
      <input type="hidden" name="token" value="${escapeHtml(token)}">
      <button type="submit" name="outcome" value="success">Simulasikan pembayaran berhasil</button>
      <button type="submit" name="outcome" value="failed">Simulasikan pembayaran gagal</button>
    </form>
    <p><strong>MODE SIMULASI:</strong> tombol ini tidak membuka DANA dan tidak memindahkan uang.</p>`;
    return res.send(htmlPage({
      title: 'Checkout Simulasi VOCA-TechXpo',
      heading: 'Checkout MOCK Payment',
      message: 'Ini adalah halaman demonstrasi pembayaran untuk proyek akademik VOCA-TechXpo. Tidak ada transaksi DANA atau uang sungguhan.',
      details,
      actionHtml,
    }));
  } catch (error) {
    console.error('Mock checkout page failed:', error?.message || error);
    return res.status(500).send(htmlPage({ title: 'Kesalahan server', heading: 'Checkout tidak dapat dibuka', message: 'Silakan kembali ke aplikasi dan coba lagi.' }));
  }
});

function backToAppHtml(bookingId, status, provider) {
  const returnUrl = appendReturnParams(bookingId, status, provider);
  if (!returnUrl) return '<p>Kembali ke VOCA-TechXpo dan buka menu Pesanan Saya untuk memeriksa status.</p>';
  return `<p><a href="${escapeHtml(returnUrl)}">Kembali ke VOCA-TechXpo</a></p>`;
}

app.post('/api/payments/mock/complete', async (req, res) => {
  if (PAYMENT_MODE !== 'mock') return publicError(res, 404, 'Mock payment tidak aktif.');
  try {
    const transactionId = String(req.body?.transactionId || '').trim();
    const token = String(req.body?.token || '').trim();
    const outcome = String(req.body?.outcome || '').trim().toLowerCase();
    if (!transactionId || !['success', 'failed'].includes(outcome)) {
      return res.status(400).send(htmlPage({ title: 'Permintaan tidak valid', heading: 'Pilihan simulasi tidak valid', message: 'Silakan kembali ke halaman checkout.' }));
    }

    const { data: transaction, error } = await admin
      .from('payment_transactions')
      .select('*')
      .eq('id', transactionId)
      .eq('provider', 'MOCK')
      .maybeSingle();
    if (error) throw error;
    if (!transaction || !verifyMockCheckoutSignature(transaction.id, transaction.expires_at, token)) {
      return res.status(403).send(htmlPage({ title: 'Tautan tidak valid', heading: 'Tautan simulasi tidak valid', message: 'Buka ulang checkout dari aplikasi VOCA-TechXpo.' }));
    }
    if (transaction.status === 'PAID') {
      return res.send(htmlPage({
        title: 'Simulasi sudah selesai', heading: 'Pembayaran simulasi sudah tercatat',
        message: 'Transaksi MOCK ini sudah berstatus PAID. Tidak ada uang sungguhan yang diproses.',
        actionHtml: backToAppHtml(transaction.booking_id, 'success', 'MOCK'),
      }));
    }
    if (transaction.status !== 'PENDING') {
      return res.status(409).send(htmlPage({ title: 'Transaksi tidak aktif', heading: 'Transaksi tidak dapat diproses', message: 'Status transaksi bukan PENDING. Buat checkout baru dari aplikasi.' }));
    }
    if (!transaction.expires_at || new Date(transaction.expires_at).getTime() <= Date.now()) {
      await admin.from('payment_transactions')
        .update({ status: 'EXPIRED', updated_at: new Date().toISOString() })
        .eq('id', transaction.id);
      return res.status(410).send(htmlPage({ title: 'Checkout kedaluwarsa', heading: 'Waktu simulasi berakhir', message: 'Buat checkout baru dari aplikasi.' }));
    }

    if (outcome === 'failed') {
      const { error: failError } = await admin.from('payment_transactions')
        .update({
          status: 'FAILED',
          webhook_payload: { source: 'MOCK_CHECKOUT', simulated: true, outcome: 'failed', simulated_at: new Date().toISOString() },
          updated_at: new Date().toISOString(),
        })
        .eq('id', transaction.id)
        .eq('status', 'PENDING');
      if (failError) throw failError;
      return res.send(htmlPage({
        title: 'Simulasi gagal', heading: 'Pembayaran simulasi gagal',
        message: 'Tidak ada uang yang diproses. Status pembayaran pesanan tetap menunggu pembayaran.',
        actionHtml: backToAppHtml(transaction.booking_id, 'failed', 'MOCK'),
      }));
    }

    const now = new Date().toISOString();
    const { data: paidTransaction, error: paidError } = await admin.from('payment_transactions')
      .update({
        status: 'PAID',
        paid_at: now,
        webhook_payload: { source: 'MOCK_CHECKOUT', simulated: true, outcome: 'success', simulated_at: now },
        updated_at: now,
      })
      .eq('id', transaction.id)
      .eq('status', 'PENDING')
      .select('id')
      .maybeSingle();
    if (paidError) throw paidError;
    if (!paidTransaction) {
      return res.status(409).send(htmlPage({ title: 'Transaksi berubah', heading: 'Status transaksi berubah', message: 'Periksa kembali status pesanan di VOCA-TechXpo.' }));
    }

    const { data: updatedBooking, error: bookingError } = await admin.from('event_bookings')
      .update({ payment_status: 'approved' })
      .eq('id', transaction.booking_id)
      .eq('client_id', transaction.client_id)
      .select('id')
      .maybeSingle();
    if (bookingError) throw bookingError;
    if (!updatedBooking) throw new Error('Pesanan tidak ditemukan saat memperbarui status simulasi.');

    return res.send(htmlPage({
      title: 'Pembayaran simulasi berhasil',
      heading: 'Pembayaran simulasi berhasil!',
      message: 'Status pesanan diperbarui sebagai pembayaran MOCK/PAID untuk demonstrasi. Tidak ada uang sungguhan yang diproses melalui DANA.',
      details: `<p>Referensi simulasi: <strong>${escapeHtml(transaction.partner_reference_no)}</strong></p><p>Nominal simulasi: <strong>${escapeHtml(rupiah(transaction.amount))}</strong></p>`,
      actionHtml: backToAppHtml(transaction.booking_id, 'success', 'MOCK'),
    }));
  } catch (error) {
    console.error('Mock payment completion failed:', error?.message || error);
    return res.status(500).send(htmlPage({ title: 'Kesalahan server', heading: 'Simulasi belum dapat diselesaikan', message: 'Periksa log backend dan status pesanan di VOCA-TechXpo.' }));
  }
});

// Halaman return hanya memberi informasi. Redirect browser tidak pernah dijadikan bukti pembayaran.
app.get('/payment/finish', (req, res) => {
  const bookingId = String(req.query.bookingId || '');
  const mode = String(req.query.paymentMode || PAYMENT_MODE).toUpperCase();
  return res.send(htmlPage({
    title: 'Kembali ke VOCA-TechXpo',
    heading: 'Terima kasih telah kembali',
    message: `Anda kembali dari proses pembayaran (${mode}). Status pembayaran harus diperiksa dari data pesanan di VOCA-TechXpo; halaman redirect tidak mengesahkan pembayaran.`,
    details: bookingId ? `<p>Referensi pesanan: <strong>${escapeHtml(bookingId)}</strong></p>` : '',
    actionHtml: FRONTEND_RETURN_URL && !FRONTEND_RETURN_URL.endsWith('/payment/finish')
      ? `<p><a href="${escapeHtml(FRONTEND_RETURN_URL)}">Kembali ke aplikasi</a></p>`
      : '<p>Kembali ke aplikasi VOCA-TechXpo dan buka menu Pesanan Saya.</p>',
  }));
});

if (PAYMENT_MODE === 'dana') {
  app.post('/v1.0/debit/notify', async (req, res) => {
    try {
      const rawBody = Buffer.isBuffer(req.body) ? req.body.toString('utf8') : String(req.body || '');
      const headers = Object.fromEntries(Object.entries(req.headers).map(([key, value]) => [
        key.toUpperCase(), Array.isArray(value) ? value[0] : String(value || ''),
      ]));
      const notify = webhookParser.parseWebhook(req.method, '/v1.0/debit/notify', headers, rawBody);
      if (String(notify.merchantId || '') !== process.env.DANA_MERCHANT_ID) {
        throw new Error('Merchant ID webhook tidak cocok.');
      }

      const partnerRef = String(notify.originalPartnerReferenceNo || '');
      if (!partnerRef) throw new Error('Partner reference pada webhook kosong.');
      const { data: transaction, error: readError } = await admin
        .from('payment_transactions')
        .select('*')
        .eq('partner_reference_no', partnerRef)
        .eq('provider', 'DANA')
        .maybeSingle();
      if (readError) throw readError;
      if (!transaction) throw new Error('Transaksi DANA tidak ditemukan.');
      if (String(notify.originalReferenceNo || '') && transaction.dana_reference_no && String(notify.originalReferenceNo) !== String(transaction.dana_reference_no)) {
        throw new Error('DANA reference tidak cocok.');
      }
      const notifyAmount = Math.round(Number(notify.amount?.value));
      if (String(notify.amount?.currency || '') !== 'IDR' || notifyAmount !== Number(transaction.amount)) {
        throw new Error('Nominal webhook tidak cocok dengan pesanan.');
      }

      const transactionStatus = String(notify.latestTransactionStatus || '');
      if (transaction.status === 'PAID' && transactionStatus !== '00') {
        return res.status(200).json({ responseCode: '2005600', responseMessage: 'Successful' });
      }
      if (transactionStatus === '00') {
        if (transaction.status !== 'PAID') {
          const { error: txError } = await admin.from('payment_transactions').update({
            status: 'PAID',
            dana_reference_no: notify.originalReferenceNo || transaction.dana_reference_no,
            paid_at: notify.finishedTime || new Date().toISOString(),
            webhook_payload: notify,
            updated_at: new Date().toISOString(),
          }).eq('id', transaction.id);
          if (txError) throw txError;
          const { error: bookingError } = await admin.from('event_bookings')
            .update({ payment_status: 'approved' })
            .eq('id', transaction.booking_id)
            .eq('client_id', transaction.client_id);
          if (bookingError) throw bookingError;
        }
      } else if (transactionStatus === '05') {
        await admin.from('payment_transactions').update({
          status: 'EXPIRED', webhook_payload: notify, updated_at: new Date().toISOString(),
        }).eq('id', transaction.id);
        await admin.from('event_bookings').update({ payment_status: 'pending' })
          .eq('id', transaction.booking_id)
          .eq('client_id', transaction.client_id);
      } else {
        await admin.from('payment_transactions').update({
          status: 'PENDING', webhook_payload: notify, updated_at: new Date().toISOString(),
        }).eq('id', transaction.id);
      }
      return res.status(200).json({ responseCode: '2005600', responseMessage: 'Successful' });
    } catch (error) {
      console.error('DANA Finish Notify rejected:', error?.message || error);
      return res.status(400).json({ responseCode: '4005600', responseMessage: 'Invalid notification' });
    }
  });
} else {
  app.post('/v1.0/debit/notify', (_req, res) => publicError(res, 404, 'DANA webhook tidak aktif saat PAYMENT_MODE=mock.'));
}

export { app };

if (process.env.NETLIFY !== 'true' && !process.env.AWS_LAMBDA_FUNCTION_NAME) {
  app.listen(PORT, '0.0.0.0', () => {
    console.log(`VOCA-TechXpo payment API listening on port ${PORT}`);
    console.log(`PAYMENT_MODE=${PAYMENT_MODE.toUpperCase()}`);

    if (PAYMENT_MODE === 'mock') {
      console.log('MOCK MODE: no DANA API call and no real money is processed.');
    } else {
      console.log(`DANA environment: ${(process.env.DANA_ENV || 'sandbox').toUpperCase()}`);
    }
  });
}

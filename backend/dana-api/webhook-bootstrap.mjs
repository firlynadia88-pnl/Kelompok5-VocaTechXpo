import express from 'express';

const app = express();
const port = Number(process.env.PORT || 8080);

app.disable('x-powered-by');
app.use(express.json({ limit: '1mb' }));

app.get('/health', (_req, res) => {
  res.status(200).json({
    status: 'ok',
    mode: 'temporary-webhook-bootstrap',
  });
});

// Temporary redirect endpoint for DANA Sandbox URL initialization.
// It displays the returned parameters only; it does NOT verify or finalize payment.
app.get('/payment/finish', (req, res) => {
  const esc = (value) => String(value ?? '').replace(/[&<>"']/g, (char) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[char]);

  const originalReferenceNo = esc(req.query.originalReferenceNo);
  const originalPartnerReferenceNo = esc(req.query.originalPartnerReferenceNo);
  const merchantId = esc(req.query.merchantId);
  const status = esc(req.query.status);

  res.status(200).type('html').send(`<!doctype html>
<html lang="id">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Kembali ke VOCA-TechXpo</title>
  <style>
    body{font-family:Arial,sans-serif;background:#f5f1ff;color:#24153f;margin:0;padding:32px;display:grid;min-height:calc(100vh - 64px);place-items:center}
    main{max-width:560px;width:100%;background:#fff;border:1px solid #e7ddff;border-radius:20px;padding:28px;box-shadow:0 12px 40px #32105b18}
    h1{font-size:24px;margin:0 0 12px}p{line-height:1.6;color:#625779}.note{background:#f4efff;border-radius:12px;padding:14px;font-size:14px;overflow-wrap:anywhere}
  </style>
</head>
<body>
  <main>
    <h1>Terima kasih telah kembali</h1>
    <p>Anda telah kembali dari halaman pembayaran DANA ke VOCA-TechXpo.</p>
    <p>Status pembayaran akan diperiksa oleh server melalui notifikasi resmi DANA. Halaman ini sendiri tidak menetapkan pembayaran sebagai berhasil.</p>
    <div class="note">
      <strong>Status dari redirect:</strong> ${status || 'Tidak tersedia'}<br>
      <strong>Nomor referensi DANA:</strong> ${originalReferenceNo || '-'}<br>
      <strong>Referensi pesanan:</strong> ${originalPartnerReferenceNo || '-'}<br>
      <strong>Merchant ID:</strong> ${merchantId || '-'}
    </div>
    <p>Silakan kembali ke aplikasi VOCA-TechXpo dan periksa status pesanan Anda.</p>
  </main>
</body>
</html>`);
});

// Temporary endpoint for URL initialization only. Do not use this to process payments.
app.post('/v1.0/debit/notify', (_req, res) => {
  console.log('Temporary DANA webhook endpoint reached.');
  return res.status(200).json({
    responseCode: '2005600',
    responseMessage: 'Successful',
  });
});

app.listen(port, '0.0.0.0', () => {
  console.log(`Temporary webhook bootstrap listening on http://localhost:${port}`);
  console.log('Setup only: do not process payment tests with this temporary server.');
});

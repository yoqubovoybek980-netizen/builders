require('dotenv').config();
const logger = require('./config/logger');
const crypto = require('crypto');
globalThis.crypto = crypto;

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const path = require('path');
const connectDB = require('./config/db');
const authRoutes = require('./routes/auth');
const rateLimit = require('express-rate-limit');
const rideRoutes = require('./routes/ride');
const adminRoutes = require('./routes/admin');
const landmarkRoutes = require('./routes/landmarks');

const app = express();
app.set('trust proxy', true);

app.use(cors());
app.use(helmet({
  crossOriginResourcePolicy: false,
  contentSecurityPolicy: false,
}));
app.use(express.json());

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 daqiqa
  max: 100, // har IP uchun 15 daqiqada maksimal 100 so'rov
  message: { message: 'Juda ko\'p urinish, keyinroq qayta urinib ko\'ring' },
});

connectDB();

app.use('/api/auth', authLimiter, authRoutes);
app.use('/api/rides', rideRoutes);
app.use('/api/admin', adminRoutes);
app.use('/api/landmarks', landmarkRoutes);

app.use('/admin', express.static(path.join(__dirname, 'public', 'admin')));

// Flutter web build (flutter build web) papkasi.
// Standart: ../taxi_app/build/web, .env dagi WEB_BUILD_DIR bilan o'zgartirish mumkin.
const webBuildDir = process.env.WEB_BUILD_DIR || path.join(__dirname, '..', 'taxi_app', 'build', 'web');
app.use(express.static(webBuildDir));

app.get('/', (req, res) => {
  res.send('Taxi backend ishlayapti');
});

process.on('uncaughtException', (err) => {
  logger.error(`KUTILMAGAN XATO: ${err.stack || err}`);
});

process.on('unhandledRejection', (reason) => {
  logger.error(`KUTILMAGAN PROMISE XATOSI: ${reason}`);
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log('Server ishga tushdi: http://localhost:' + PORT);
});

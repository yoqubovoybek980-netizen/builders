const express = require('express');
const router = express.Router();
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
require('dotenv').config();
const logger = require('../config/logger');

const ADMIN_TOKEN_KEY = process.env.ADMIN_TOKEN_KEY;

function authCheck(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader) return res.status(401).json({ message: 'Token topilmadi' });
  const token = authHeader.split(' ')[1];
  try {
    req.user = jwt.verify(token, process.env.JWT_SECRET);
    next();
  } catch (err) {
    return res.status(401).json({ message: 'Token noto\'g\'ri' });
  }
}

// Ro'yxatdan o'tish (faqat yo'lovchi)
router.post('/register', async (req, res) => {
  try {
    const { name, phone, password, role } = req.body;

    if (!password || password.length < 6) {
      return res.status(400).json({ message: 'Parol kamida 6 belgidan iborat bo\'lishi kerak' });
    }

    const phoneRegex = /^\+?[0-9]{9,15}$/;
    if (!phone || !phoneRegex.test(phone)) {
      return res.status(400).json({ message: 'Telefon raqam noto\'g\'ri formatda' });
    }

    if (!name || name.trim().length < 2) {
      return res.status(400).json({ message: 'Ism kamida 2 belgidan iborat bo\'lishi kerak' });
    }

    if (role === 'driver' || role === 'admin' || role === 'operator') {
      return res.status(403).json({ message: 'Bu rol uchun ro\'yxatdan o\'tish taqiqlangan' });
    }

    const existingUser = await User.findOne({ phone });
    if (existingUser) {
      return res.status(400).json({ message: 'Bu telefon raqam allaqachon ro\'yxatdan o\'tgan' });
    }

    const hashedPassword = await bcrypt.hash(password, 10);

    const user = await User.create({
      name,
      phone,
      password: hashedPassword,
      role: 'rider',
    });

    res.status(201).json({ message: 'Ro\'yxatdan o\'tildi', userId: user._id });
  } catch (err) {
    logger.error('REGISTER XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Faqat admin token kaliti orqali ro'yxatdan o'tish (admin, operator, driver yaratish uchun)
router.post('/register-admin', async (req, res) => {
  try {
    const { name, phone, password, role, adminTokenKey, carNumber } = req.body;

    if (adminTokenKey !== ADMIN_TOKEN_KEY) {
      return res.status(403).json({ message: 'Noto\'g\'ri admin kaliti' });
    }

    if (!['driver', 'operator', 'admin'].includes(role)) {
      return res.status(400).json({ message: 'Noto\'g\'ri rol' });
    }

    const existingUser = await User.findOne({ phone });
    if (existingUser) {
      return res.status(400).json({ message: 'Bu telefon raqam allaqachon ro\'yxatdan o\'tgan' });
    }

    const hashedPassword = await bcrypt.hash(password, 10);

    const user = await User.create({
      name,
      phone,
      password: hashedPassword,
      role,
      carNumber: role === 'driver' ? (carNumber || null) : null,
    });

    res.status(201).json({ message: `${role} sifatida ro'yxatdan o'tkazildi`, userId: user._id });
  } catch (err) {
    logger.error('REGISTER-ADMIN XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Kirish
router.post('/login', async (req, res) => {
  try {
    const { phone, password } = req.body;

    const user = await User.findOne({ phone });
    if (!user) {
      return res.status(400).json({ message: 'Foydalanuvchi topilmadi' });
    }

    const isMatch = await bcrypt.compare(password, user.password);
    if (!isMatch) {
      return res.status(400).json({ message: 'Parol noto\'g\'ri' });
    }

    if (user.isBlocked) {
      return res.status(403).json({ message: 'Hisobingiz bloklangan' });
    }

    user.lastLoginIp = req.ip;
    user.lastSeenAt = new Date();
    user.lastLoginAt = new Date();
    await user.save();

    const token = jwt.sign(
      { id: user._id, role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: '7d' }
    );

    const avgRating = user.ratingCount > 0 ? (user.ratingSum / user.ratingCount).toFixed(1) : null;

    res.json({
      message: 'Kirish muvaffaqiyatli',
      token,
      user: {
        id: user._id,
        name: user.name,
        username: user.username,
        phone: user.phone,
        role: user.role,
        profilePhoto: user.profilePhoto,
        rating: avgRating
      }
    });
  } catch (err) {
    logger.error('LOGIN XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Haydovchi joylashuvini yangilash
router.post('/update-location', authCheck, async (req, res) => {
  try {
    const { lat, lng } = req.body;
    await User.findByIdAndUpdate(req.user.id, {
      location: { type: 'Point', coordinates: [lng, lat] },
      lastSeenAt: new Date(),
    });
    res.json({ message: 'Joylashuv yangilandi' });
  } catch (err) {
    logger.error('LOCATION XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// O'z profilini olish
router.get('/profile', authCheck, async (req, res) => {
  try {
    const user = await User.findById(req.user.id);
    if (!user) return res.status(404).json({ message: 'Foydalanuvchi topilmadi' });

    const avgRating = user.ratingCount > 0 ? (user.ratingSum / user.ratingCount).toFixed(1) : null;

    res.json({
      user: {
        id: user._id,
        name: user.name,
        username: user.username,
        phone: user.phone,
        role: user.role,
        profilePhoto: user.profilePhoto,
        rating: avgRating
      }
    });
  } catch (err) {
    logger.error('PROFILE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Profilni yangilash (ism, username, telefon, rasm)
router.put('/profile', authCheck, async (req, res) => {
  try {
    const { name, username, phone, profilePhoto } = req.body;
    const updateData = {};

    if (name) updateData.name = name;
    if (profilePhoto !== undefined) updateData.profilePhoto = profilePhoto;

    if (username) {
      const existing = await User.findOne({ username, _id: { $ne: req.user.id } });
      if (existing) {
        return res.status(400).json({ message: 'Bu username band' });
      }
      updateData.username = username;
    }

    if (phone) {
      const existing = await User.findOne({ phone, _id: { $ne: req.user.id } });
      if (existing) {
        return res.status(400).json({ message: 'Bu telefon raqam band' });
      }
      updateData.phone = phone;
    }

    const user = await User.findByIdAndUpdate(req.user.id, updateData, { new: true });

    res.json({
      message: 'Profil yangilandi',
      user: {
        id: user._id,
        name: user.name,
        username: user.username,
        phone: user.phone,
        role: user.role,
        profilePhoto: user.profilePhoto,
      }
    });
  } catch (err) {
    logger.error('PROFILE UPDATE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Parolni yangilash
router.put('/change-password', authCheck, async (req, res) => {
  try {
    const { oldPassword, newPassword } = req.body;
    const user = await User.findById(req.user.id);

    const isMatch = await bcrypt.compare(oldPassword, user.password);
    if (!isMatch) {
      return res.status(400).json({ message: 'Eski parol noto\'g\'ri' });
    }

    user.password = await bcrypt.hash(newPassword, 10);
    await user.save();

    res.json({ message: 'Parol yangilandi' });
  } catch (err) {
    logger.error('PASSWORD XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Har qanday login qilgan foydalanuvchi o'zini "online" deb belgilaydi
router.post('/heartbeat', authCheck, async (req, res) => {
  try {
    await User.findByIdAndUpdate(req.user.id, { lastSeenAt: new Date() });
    res.json({ message: 'ok' });
  } catch (err) {
    res.status(500).json({ message: 'Xato' });
  }
});

// Har qanday login qilgan foydalanuvchi barcha haydovchilar ro'yxatini ko'radi
router.get('/drivers-list', authCheck, async (req, res) => {
  try {
    const drivers = await User.find({ role: 'driver', isBlocked: false })
      .select('name phone carNumber lastSeenAt');
    res.json({ drivers });
  } catch (err) {
    res.status(500).json({ message: 'Xato' });
  }
});

module.exports = router;

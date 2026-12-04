const express = require('express');
const router = express.Router();
const jwt = require('jsonwebtoken');
const Landmark = require('../models/Landmark');
require('dotenv').config();
const logger = require('../config/logger');

function requireAdmin(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader) return res.status(401).json({ message: 'Token topilmadi' });
  const token = authHeader.split(' ')[1];
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    if (decoded.role !== 'admin') {
      return res.status(403).json({ message: 'Ruxsat yo\'q' });
    }
    req.user = decoded;
    next();
  } catch (err) {
    return res.status(401).json({ message: 'Token noto\'g\'ri' });
  }
}

// Hammaga ochiq — ilova xaritada ko'rsatish uchun ishlatadi
router.get('/', async (req, res) => {
  try {
    const landmarks = await Landmark.find();
    res.json({ landmarks });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Faqat admin qo'sha oladi
router.post('/', requireAdmin, async (req, res) => {
  try {
    const { name, category, lat, lng } = req.body;
    const landmark = await Landmark.create({ name, category, lat, lng });
    res.status(201).json({ message: 'Qo\'shildi', landmark });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Faqat admin o'chira oladi
router.delete('/:id', requireAdmin, async (req, res) => {
  try {
    await Landmark.findByIdAndDelete(req.params.id);
    res.json({ message: 'O\'chirildi' });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

module.exports = router;

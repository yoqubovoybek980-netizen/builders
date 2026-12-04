const express = require('express');
const router = express.Router();
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const Ride = require('../models/Ride');
const Settings = require('../models/Settings');
require('dotenv').config();
const logger = require('../config/logger');

function requireRole(...roles) {
  return (req, res, next) => {
    const authHeader = req.headers.authorization;
    if (!authHeader) return res.status(401).json({ message: 'Token topilmadi' });
    const token = authHeader.split(' ')[1];
    try {
      const decoded = jwt.verify(token, process.env.JWT_SECRET);
      if (!roles.includes(decoded.role)) {
        return res.status(403).json({ message: 'Ruxsat yo\'q' });
      }
      req.user = decoded;
      next();
    } catch (err) {
      return res.status(401).json({ message: 'Token noto\'g\'ri' });
    }
  };
}

// ---------- ADMIN ----------

router.get('/users', requireRole('admin', 'operator'), async (req, res) => {
  try {
    const users = await User.find().select('-password').sort({ createdAt: -1 });
    res.json({ users });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.put('/users/:id/block', requireRole('admin'), async (req, res) => {
  try {
    const { blocked } = req.body;
    await User.findByIdAndUpdate(req.params.id, { isBlocked: blocked });
    res.json({ message: blocked ? 'Foydalanuvchi bloklandi' : 'Blok bekor qilindi' });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.get('/stats', requireRole('admin'), async (req, res) => {
  try {
    const totalUsers = await User.countDocuments();
    const totalDrivers = await User.countDocuments({ role: 'driver' });
    const totalRiders = await User.countDocuments({ role: 'rider' });
    const totalRides = await Ride.countDocuments();
    const completedRides = await Ride.countDocuments({ status: 'completed' });
    const activeRides = await Ride.countDocuments({ status: { $in: ['pending', 'accepted', 'ongoing'] } });

    res.json({
      totalUsers, totalDrivers, totalRiders,
      totalRides, completedRides, activeRides,
    });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.get('/settings', requireRole('admin', 'operator'), async (req, res) => {
  try {
    let settings = await Settings.findOne();
    if (!settings) settings = await Settings.create({ pricePerKm: 2000 });
    res.json({ settings });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.put('/settings', requireRole('admin'), async (req, res) => {
  try {
    const { pricePerKm } = req.body;
    if (typeof pricePerKm !== 'number' || pricePerKm <= 0 || pricePerKm > 1000000) {
      return res.status(400).json({ message: 'Narx noto\'g\'ri' });
    }
    let settings = await Settings.findOne();
    if (!settings) {
      settings = await Settings.create({ pricePerKm });
    } else {
      settings.pricePerKm = pricePerKm;
      await settings.save();
    }
    res.json({ message: 'Narx yangilandi', settings });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// ---------- OPERATOR ----------

router.get('/rides/active', requireRole('operator', 'admin'), async (req, res) => {
  try {
    const rides = await Ride.find({ status: { $in: ['pending', 'accepted', 'ongoing'] } })
      .populate('rider', 'name phone')
      .populate('driver', 'name phone')
      .sort({ createdAt: -1 });
    res.json({ rides });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.get('/drivers/available', requireRole('operator', 'admin'), async (req, res) => {
  try {
    const drivers = await User.find({ role: 'driver', isBlocked: false }).select('name phone location carNumber lastSeenAt');
    res.json({ drivers });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Operator qo'lda buyurtma yaratadi (telefon qo'ng'irog'i orqali)
router.post('/rides/create', requireRole('operator', 'admin'), async (req, res) => {
  try {
    const { riderPhone, pickupLat, pickupLng, pickupText, destLat, destLng, destinationText } = req.body;
    const { getDistanceKm } = require('../utils/distance');

    let settings = await Settings.findOne();
    const pricePerKm = settings ? settings.pricePerKm : 2000;

    const distanceKm = getDistanceKm(pickupLat, pickupLng, destLat, destLng);
    const price = Math.round(distanceKm * pricePerKm);

    const rider = await User.findOne({ phone: riderPhone });

    const ride = await Ride.create({
      rider: rider ? rider._id : null,
      pickupLocation: { lat: pickupLat, lng: pickupLng },
      pickupText: pickupText || '',
      destinationLocation: { lat: destLat, lng: destLng },
      destinationText: destinationText || '',
      distanceKm: Math.round(distanceKm * 10) / 10,
      price,
      status: 'pending',
    });

    res.status(201).json({ message: 'Buyurtma yaratildi', ride });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Operator buyurtmaga haydovchi biriktiradi
router.post('/rides/:id/assign', requireRole('operator', 'admin'), async (req, res) => {
  try {
    const { driverId } = req.body;
    const ride = await Ride.findById(req.params.id);
    if (!ride) return res.status(404).json({ message: 'Buyurtma topilmadi' });

    ride.driver = driverId;
    ride.status = 'accepted';
    await ride.save();

    res.json({ message: 'Haydovchi biriktirildi', ride });
  } catch (err) {
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

module.exports = router;

const express = require('express');
const router = express.Router();
const jwt = require('jsonwebtoken');
require('dotenv').config();
const logger = require('../config/logger');
const Ride = require('../models/Ride');
const User = require('../models/User');
const { getDistanceKm } = require('../utils/distance');

const Settings = require('../models/Settings');

async function getPricePerKm() {
  let settings = await Settings.findOne();
  if (!settings) {
    settings = await Settings.create({ pricePerKm: 2000 });
  }
  return settings.pricePerKm;
}

function authMiddleware(req, res, next) {
  const authHeader = req.headers.authorization;
  if (!authHeader) {
    return res.status(401).json({ message: 'Token topilmadi' });
  }
  const token = authHeader.split(' ')[1];
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    req.user = decoded;
    next();
  } catch (err) {
    return res.status(401).json({ message: 'Token noto\'g\'ri yoki muddati o\'tgan' });
  }
}

async function reverseGeocode(lat, lng) {
  try {
    const res = await fetch(
      `https://nominatim.openstreetmap.org/reverse?lat=${lat}&lon=${lng}&format=json`,
      { headers: { 'User-Agent': 'taxi_app' } }
    );
    const data = await res.json();
    return data.display_name || '';
  } catch (err) {
    return '';
  }
}

router.post('/request', authMiddleware, async (req, res) => {
  try {
    const { pickupLat, pickupLng, destLat, destLng, destinationText, pickupText } = req.body;

    if (
      typeof pickupLat !== 'number' || typeof pickupLng !== 'number' ||
      typeof destLat !== 'number' || typeof destLng !== 'number' ||
      pickupLat < -90 || pickupLat > 90 || destLat < -90 || destLat > 90 ||
      pickupLng < -180 || pickupLng > 180 || destLng < -180 || destLng > 180
    ) {
      return res.status(400).json({ message: 'Koordinatalar noto\'g\'ri' });
    }

    const pricePerKm = await getPricePerKm();
    const distanceKm = getDistanceKm(pickupLat, pickupLng, destLat, destLng);
    const price = Math.round(distanceKm * pricePerKm);

    let finalPickupText = pickupText;
    let finalDestText = destinationText;

    if (!finalPickupText) {
      finalPickupText = await reverseGeocode(pickupLat, pickupLng);
    }
    if (!finalDestText) {
      finalDestText = await reverseGeocode(destLat, destLng);
    }

    const ride = await Ride.create({
      rider: req.user.id,
      pickupLocation: { lat: pickupLat, lng: pickupLng },
      pickupText: finalPickupText || '',
      destinationLocation: { lat: destLat, lng: destLng },
      destinationText: finalDestText || '',
      distanceKm: Math.round(distanceKm * 10) / 10,
      price,
      status: 'pending',
    });

    res.status(201).json({ message: 'Buyurtma yaratildi', ride });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.get('/my-rides', authMiddleware, async (req, res) => {
  try {
    const rides = await Ride.find({ rider: req.user.id }).sort({ createdAt: -1 });
    res.json({ rides });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.get('/:id', authMiddleware, async (req, res) => {
  try {
    const ride = await Ride.findById(req.params.id)
      .populate('driver', 'name phone location profilePhoto ratingSum ratingCount')
      .populate('rider', 'name phone profilePhoto ratingSum ratingCount');
    if (!ride) {
      return res.status(404).json({ message: 'Buyurtma topilmadi' });
    }
    res.json({ ride });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.get('/pending/list', authMiddleware, async (req, res) => {
  try {
    const driverLat = parseFloat(req.query.lat);
    const driverLng = parseFloat(req.query.lng);

    let rides = await Ride.find({ status: 'pending' }).sort({ createdAt: -1 });

    if (!isNaN(driverLat) && !isNaN(driverLng)) {
      rides = rides.map(ride => {
        const d = getDistanceKm(driverLat, driverLng, ride.pickupLocation.lat, ride.pickupLocation.lng);
        return { ride, distanceToDriver: Math.round(d * 10) / 10 };
      }).sort((a, b) => a.distanceToDriver - b.distanceToDriver)
        .map(item => ({ ...item.ride.toObject(), distanceToDriver: item.distanceToDriver }));
    }

    res.json({ rides });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.post('/:id/accept', authMiddleware, async (req, res) => {
  try {
    const ride = await Ride.findById(req.params.id);
    if (!ride) {
      return res.status(404).json({ message: 'Buyurtma topilmadi' });
    }
    if (ride.status !== 'pending') {
      return res.status(400).json({ message: 'Bu buyurtma allaqachon qabul qilingan' });
    }

    ride.driver = req.user.id;
    ride.status = 'accepted';
    await ride.save();

    const populated = await Ride.findById(ride._id)
      .populate('driver', 'name phone location profilePhoto ratingSum ratingCount')
      .populate('rider', 'name phone profilePhoto ratingSum ratingCount');

    res.json({ message: 'Buyurtma qabul qilindi', ride: populated });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.post('/:id/complete', authMiddleware, async (req, res) => {
  try {
    const ride = await Ride.findById(req.params.id);
    if (!ride) {
      return res.status(404).json({ message: 'Buyurtma topilmadi' });
    }
    ride.status = 'completed';
    await ride.save();
    res.json({ message: 'Safar yakunlandi', ride });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

router.post('/:id/cancel', authMiddleware, async (req, res) => {
  try {
    const ride = await Ride.findById(req.params.id);
    if (!ride) {
      return res.status(404).json({ message: 'Buyurtma topilmadi' });
    }
    if (ride.status === 'completed' || ride.status === 'cancelled') {
      return res.status(400).json({ message: 'Bu buyurtmani bekor qilib bo\'lmaydi' });
    }
    ride.status = 'cancelled';
    await ride.save();
    res.json({ message: 'Buyurtma bekor qilindi', ride });
  } catch (err) {
    logger.error('RIDE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

// Faqat haydovchini baholash (yo'lovchi haydovchini baholaydi)
router.post('/:id/rate', authMiddleware, async (req, res) => {
  try {
    const { rating } = req.body;
    const ride = await Ride.findById(req.params.id);
    if (!ride) {
      return res.status(404).json({ message: 'Buyurtma topilmadi' });
    }
    if (ride.status !== 'completed') {
      return res.status(400).json({ message: 'Faqat yakunlangan safarni baholash mumkin' });
    }
    if (ride.driverRating) return res.status(400).json({ message: 'Allaqachon baholangan' });

    ride.driverRating = rating;
    await ride.save();

    await User.findByIdAndUpdate(ride.driver, {
      $inc: { ratingSum: rating, ratingCount: 1 }
    });

    res.json({ message: 'Baho qo\'yildi' });
  } catch (err) {
    logger.error('RATE XATOSI:', err);
    res.status(500).json({ message: 'Xato', error: err.message });
  }
});

module.exports = router;

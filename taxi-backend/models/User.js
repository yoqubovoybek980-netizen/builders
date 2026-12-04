const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
  name: { type: String, required: true },
  username: { type: String, unique: true, sparse: true },
  phone: { type: String, required: true, unique: true },
  password: { type: String, required: true },
  role: { type: String, enum: ['rider', 'driver', 'operator', 'admin'], required: true },
  profilePhoto: { type: String, default: null },
  location: {
    type: { type: String, enum: ['Point'], default: 'Point' },
    coordinates: { type: [Number], default: [0, 0] }
  },
  isAvailable: { type: Boolean, default: true },
  isBlocked: { type: Boolean, default: false },
  ratingSum: { type: Number, default: 0 },
  ratingCount: { type: Number, default: 0 },
  lastLoginIp: { type: String, default: null },
  lastLoginAt: { type: Date, default: null },
  carNumber: { type: String, default: null },
  lastSeenAt: { type: Date, default: null },
}, { timestamps: true });

userSchema.index({ location: '2dsphere' });

module.exports = mongoose.model('User', userSchema);

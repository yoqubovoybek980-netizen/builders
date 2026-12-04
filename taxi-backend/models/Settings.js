const mongoose = require('mongoose');

const settingsSchema = new mongoose.Schema({
  pricePerKm: { type: Number, default: 2000 },
});

module.exports = mongoose.model('Settings', settingsSchema);

const mongoose = require('mongoose');

const landmarkSchema = new mongoose.Schema({
  name: { type: String, required: true },
  category: { type: String, enum: ['school', 'government', 'hospital', 'market', 'mosque', 'other'], default: 'other' },
  lat: { type: Number, required: true },
  lng: { type: Number, required: true },
}, { timestamps: true });

module.exports = mongoose.model('Landmark', landmarkSchema);

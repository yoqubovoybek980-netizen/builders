const mongoose = require('mongoose');

const rideSchema = new mongoose.Schema({
  rider: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
  driver: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
  pickupLocation: {
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
  },
  pickupText: { type: String, default: '' },
  destinationLocation: {
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
  },
  destinationText: { type: String, default: '' },
  distanceKm: { type: Number, default: 0 },
  price: { type: Number, default: 0 },
  status: {
    type: String,
    enum: ['pending', 'accepted', 'ongoing', 'completed', 'cancelled'],
    default: 'pending',
  },
  riderRating: { type: Number, default: null },
  driverRating: { type: Number, default: null },
}, { timestamps: true });

module.exports = mongoose.model('Ride', rideSchema);

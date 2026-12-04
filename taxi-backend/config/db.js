const mongoose = require('mongoose');

const connectDB = async () => {
  try {
    await mongoose.connect(process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/taxi_app');
    console.log('MongoDB ulandi');
  } catch (err) {
    console.error('MongoDB xatosi:', err.message);
    process.exit(1);
  }
};

module.exports = connectDB;

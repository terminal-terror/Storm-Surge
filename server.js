const express = require('express');
const axios = require('axios');
const app = express();

const apiClient = axios.create({
  headers: {
    'User-Agent': 'WeatherAlertApp/1.0 (contact@yourapp.com)'
  },
  timeout: 10000
});

// Thêm route cho trang chủ
app.get('/', (req, res) => {
  res.json({
    message: 'Weather Alert API',
    usage: 'GET /alerts/:lat/:lon',
    example: 'http://localhost:3000/alerts/40.7128/-74.0060'
  });
});

app.get('/alerts/:lat/:lon', async (req, res) => {
  try {
    const { lat, lon } = req.params;
    
    if (!lat || !lon || isNaN(lat) || isNaN(lon)) {
      return res.status(400).json({ error: 'Invalid coordinates' });
    }
    
    const alertsResponse = await apiClient.get(
      `https://api.weather.gov/alerts/active?point=${lat},${lon}`
    );
    
    console.log(`ALERTS for (${lat}, ${lon}):`);
    
    if (alertsResponse.data.features.length === 0) {
      console.log('No active alerts');
    } else {
      alertsResponse.data.features.forEach((alert, i) => {
        const props = alert.properties;
        console.log(`${i + 1}. ${props.event} - ${props.severity}`);
        console.log(`   Area: ${props.areaDesc}`);
      });
    }
    
    res.json({
      success: true,
      location: { lat, lon },
      alertCount: alertsResponse.data.features.length,
      alerts: alertsResponse.data.features
    });
    
  } catch (error) {
    console.log('Error:', error.message);
    res.status(500).json({ error: error.message });
  }
});

app.listen(3000, () => {
  console.log('Server running on http://localhost:3000');
  console.log('Usage: GET /alerts/:lat/:lon');
});
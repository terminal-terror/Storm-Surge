# Weather Alert App

Simple Node.js API that fetches real-time weather alerts from NOAA Weather Service based on latitude/longitude coordinates. Returns active weather warnings, watches, and advisories for any location in the United States.

## Quick Start

```bash
# Install dependencies
npm install express axios

# Run server
node server.js

# Test API (New York coordinates)
curl http://localhost:3000/alerts/40.7128/-74.0060

# Or open in browser: http://localhost:3000/alerts/40.7128/-74.0060
```
Server runs on `http://localhost:3000`

# API Endpoint: 
GET /alerts/:lat/:lon
# Example Response: 
JSON with weather alerts array, alert count, and location info.
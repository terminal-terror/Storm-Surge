## Features

### Authentication
- User sign up and login using Supabase Auth
- Role-based accounts (Client or Contractor)
- Forgot password and password reset flow

### Client Features
- Submit service requests with detailed job information
- Upload images with job requests (Flutter Web support)
- View job status and communicate with contractors

### Contractor Features
- View available jobs
- Accept jobs
- Message clients in real time

### Messaging
- Real-time chat between clients and contractors
- Conversations tied to specific jobs

### Backend Services
- Node.js + Express API
- Weather alert endpoint using api.weather.gov

---

## Tech Stack

**Frontend**
- Flutter (Web, Mobile-ready)
- Dart
- Material UI

**Backend**
- Node.js
- Express
- Axios

**Database & Auth**
- Supabase
  - Authentication
  - Postgres database
  - Realtime subscriptions
 
  ### Prerequisites
- Flutter SDK
- Node.js
- A Supabase project

### Running the Flutter App

```bash
cd landing_page
flutter pub get
flutter run -d chrome

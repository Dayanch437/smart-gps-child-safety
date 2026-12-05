# Smart GPS Safety & Location Tracker
**Akylly GPS Çaga Howpsuzlyk we Ýerleşýän Ýerini Yzarlaýyş Ulgamy**

A full-stack child safety & real-time GPS location tracking system consisting of a **Django (DRF + Channels)** backend and a **Flutter** cross-platform mobile application with bilingual **Turkmen (`tk`)** and **English (`en`)** support.

## Features
- **Unified Mobile App**: Parent Mode (*Ene-ata görnüşi*) & Child Mode (*Çaga görnüşi*).
- **6-Digit Device Pairing**: Link child devices securely to a parent account.
- **Live GPS Tracking**: Real-time OpenStreetMap view powered by Django Channels WebSockets.
- **Safe Zones (Geofencing)**: Draw circular safe zones with Haversine enter/exit alerts.
- **Emergency SOS & Check-In**: Hold-for-2s SOS button and one-tap *"Men gowy / I'm Safe"* check-in.
- **Smart Alerts**: Low battery (`<= 15%`), high speed (`>= 45 km/h`), and route history playback.
- **Demo Route Simulator**: Built-in Django management command (`simulate_route`) for indoor demos.

## Quick Start

### 1. Backend (Django)
```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python manage.py migrate
python manage.py simulate_route --delay 0
python manage.py runserver 0.0.0.0:8000
```
- Swagger API Docs: `http://127.0.0.1:8000/api/docs/`
- Django Admin: `http://127.0.0.1:8000/admin/`

### 2. Mobile App (Flutter)
```bash
cd mobile
flutter pub get
flutter run
```

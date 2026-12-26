# PolyClean

A campus waste management and smart bin reporting app built with Flutter and Supabase.

## Features

- **User Portal:** View nearby smart bins, inspect bin fill levels, submit waste/maintenance reports with photos and GPS location, and receive status notifications.
- **Admin Portal:** Monitor bin status across campus, review and resolve user reports, manage bins and users, and send broadcast alerts.

## Tech Stack

- **Frontend:** Flutter, Dart, Provider
- **Backend & Storage:** Supabase (PostgreSQL, Auth, Storage, Edge Functions)
- **Location & Notifications:** Geolocator, Firebase Cloud Messaging, Workmanager, Local Notifications

## Setup

1. Clone the repository and install dependencies:
   ```bash
   flutter pub get
   ```

2. Configure environment variables:
   ```bash
   cp .env.example .env
   ```
   Fill in your Supabase project URL and anon/publishable key in `.env`.

3. Run the app:
   ```bash
   flutter run --dart-define-from-file=.env
   ```

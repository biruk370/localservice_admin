# LocalService Ethiopia — Admin Web Dashboard

Flutter Web administration dashboard for managing **LocalService Ethiopia**.

## Features

* **Admin Login:** Phone + password login with OTP verification (restricted to `role: admin`)
* **Overview:** Key platform statistics
* **Users Management:**
  * Search users by name, phone, or email
  * Approve or revoke verified provider status (`Approve Pro` / `Verified Pro`) for users with skills
  * Suspend or unban user accounts (automatically hides/restores verified pros in Explore)
  * Tap any user row to view full profile details
* **Requests & Bookings:** View all requests and bookings with detail dialogs (original budget vs. quoted/agreed price, customer & provider contact info, status)
* **Categories:** Create, edit, and delete service categories
* **Payments:** Track all Chapa payment transactions (`pending`, `paid`, `failed`) with booking IDs and transaction references

## Local Development

```bash
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000/api/v1
```

## Production Build

```bash
flutter build web --release --dart-define=API_BASE_URL=https://<your-backend-domain>/api/v1
```

> **Note:** On Linux build servers, ensure the import casing in `lib/main.dart` matches the filename (`Admin_Api.dart` vs `admin_api.dart`).
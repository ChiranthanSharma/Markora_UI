# Markora Attendance

Android Flutter foundation for the Markora API 0.8.0 handoff. The connection screen checks the public liveness and database readiness endpoints.

Run in debug mode with labeled mock responses:

```powershell
flutter run
```

Run on an Android emulator with the backend listening on port 3000 on the same Windows host:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

For a physical device or release build, pass the backend owner's HTTPS base ending in /api/v1. Release builds require a configured API base. Activation, sign-in, device approval, and attendance are future milestones.

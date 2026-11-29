# Markora Attendance

Android Flutter app for the Markora API 0.8.0 contract. The app opens to employee sign-in. New employees can select **Activate my account** and paste the full link issued by their administrator. The top-right button switches between light and dark mode.

Run on an Android emulator with the backend listening on port 3000 on the same Windows host:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1
```

For USB testing on a physical phone, forward the debug port with `adb reverse tcp:3000 tcp:3000` and run Flutter with `--dart-define=API_BASE_URL=http://127.0.0.1:3000/api/v1`. Use the actual backend port on the host side of the forwarding rule.

Release builds require the backend's HTTPS base ending in `/api/v1`. Device approval and attendance are future milestones.

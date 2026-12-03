# CukurIn Frontend

Flutter application scaffold for the CukurIn client.

## UI foundation

- `lib/core/constants/app_colors.dart` defines the Navy & Light palette.
- `lib/core/theme/app_theme.dart` configures the Material 3 light theme and
  Plus Jakarta Sans typography.
- `lib/core/routing/` contains the initial route and route generator.
- `lib/screens/splash/splash_screen.dart` is the responsive opening screen;
  its temporary C brand mark lives in `lib/widgets/cukurin_brand_mark.dart`
  and can be replaced when final logo assets are available.
- The splash screen opens the login screen via `/login`; login links to the
  registration screen via `/register`.
- `lib/services/auth_api_client.dart` uses the REST contract at
  `/api/auth/login` and `/api/auth/register`. API base URL can be overridden
  with `--dart-define=CUKURIN_API_BASE_URL=https://api.example.com/api/`.
- Registration sends `full_name`, `email`, `phone_number`, and `password`;
  login sends `email` and `password`. Registration returns user data without a
  token; login returns `data.user` and `data.token`.
- `lib/services/auth_token_storage.dart` persists only the access token using
  platform secure storage. Passwords are never persisted.
- The initial route restores a saved session through `SessionRestoreGate`.
  The `/session` customer dashboard is protected by `AuthenticatedRoute`, and
  logout clears the saved token.
- `lib/services/customer_api_client.dart` reads customer data from
  `/api/auth/me`, `/api/barbers`, `/api/services`, `/api/bookings`, and
  `/api/queues/my`. It also lists notifications from `/api/notifications` and
  marks them read through `/api/notifications/{id}/read`. Requests use the
  existing secure access token; passwords are not stored by the dashboard.
- The dashboard presents API-backed active reservations, queue estimates,
  available services and barbers, reservation history, account details, and
  notifications. Empty and error states do not substitute sample records.
  Reservation creation is not enabled in this dashboard phase.
- `lib/widgets/` contains reusable buttons, cards, form fields, and the brand
  mark.

Plus Jakarta Sans is provided by `google_fonts`; Google Fonts can use its
runtime font-fetching behavior until the font is bundled locally.

## Validation

Run these commands from this directory:

```shell
flutter analyze
flutter test
```

Debug defaults to `http://10.0.2.2:3000/api/` on Android emulators and
`http://localhost:3000/api/` on other platforms. For a physical device or a
deployed API, set `CUKURIN_API_BASE_URL`; non-debug builds require an explicit
URL and should use HTTPS.

## Running the API and Flutter together

Use a local development/test PostgreSQL database only. Before starting the API,
confirm its local `API/.env` configuration targets that isolated database; do
not use production data or print/share `.env` values. Follow the repository
root README for initial API/database setup where needed.

1. Start PostgreSQL, then start the API in a first PowerShell terminal:

   ```powershell
   Set-Location ..\API
   npm start
   ```

   The API defaults to port `3000`. In another terminal, confirm the API and
   database are reachable with
   `Invoke-RestMethod http://localhost:3000/api/health`; expect a successful
   response before opening the app.

2. Start an Android emulator, then run Flutter in a second terminal:

   ```powershell
   Set-Location ..\Frontend
   flutter emulators
   flutter emulators --launch <emulator-id>
   flutter devices
   flutter run -d <device-id>
   ```

   Replace `<emulator-id>` with an ID shown by `flutter emulators`, then replace
   `<device-id>` with the Android device ID shown by `flutter devices`. The
   Android emulator default is
   `http://10.0.2.2:3000/api/` (`10.0.2.2` reaches the host computer; do not use
   `localhost` from the emulator). If the API uses another port or base path,
   pass `--dart-define=CUKURIN_API_BASE_URL=http://10.0.2.2:<port>/api/` to
   `flutter run`.

## Manual authentication integration test

Run these checks only against an isolated development/test database. Use a
new, synthetic email address and phone number for the test account; do not use
personal credentials. Do not copy passwords or tokens into logs, screenshots,
or reports.

1. Start PostgreSQL and the API as described above; verify `/api/health`.
2. Launch the app on the Android emulator and open **Daftar**.
3. Register the synthetic test account. Expect the API's registration success
   response and navigation back to **Masuk**; registration does not issue a
   token.
4. Confirm the account was persisted by signing in with that account (do not
   query or modify a production database).
5. After successful login, the app opens the protected `/session` route. Its
   guard calls `GET /api/auth/me`; expect the session screen only after a
   successful profile response.
6. Close and reopen the app. The token is stored in platform secure storage,
   but the current startup route is the splash screen and does not
   automatically restore/navigate to the session. Therefore, seeing the splash
   alone does not verify token persistence; the current UI has no startup flow
   to check the stored session after a cold restart. Mark this check **BELUM
   DIUJI** unless it is verified with a non-logging test harness.
7. From the session screen, log out. Expect the local token to be cleared and
   the app to leave the protected session. Do not inspect or print the token.
8. Try a wrong password and then an unregistered synthetic email. Expect a
   user-friendly login failure and no authenticated session for each attempt.
9. Stop the API process and try a login attempt. Expect a connection error, not
   a success state. Restart the API after the check.

Record each result as **BERHASIL**, **GAGAL**, or **BELUM DIUJI** based on what
actually happened. Do not treat mock-based Flutter tests as proof of a live API
or database integration.

# Dateish — Android app (Flutter + GetX)

A native Android client for the existing Dateish Next.js backend. The web app and
all backend code are untouched: the app talks to the same `/api/*` routes and the
same Socket.IO server (`server.js`).

## Features

- **Splash / session restore** — persists the backend's `accessToken` cookie and
  restores the session with `GET /api/auth/authme` on cold start.
- **Sign up** — 2-step flow copied from the web: profile photo, username /
  full name / email / password with live availability checks, gender, date of
  birth (18+), location via GPS or LocationIQ search, then
  `POST /api/auth/register` (multipart with the `dp` field).
- **Google sign-in** — `POST /api/auth/google` with the Google ID token; brand new
  accounts finish on the Google profile-completion screen
  (`POST /api/auth/google/complete`).
- **Login / logout** — cookie session, server error messages surfaced verbatim.
- **Explore** — Tinder-style cards from `GET /api/explore` with "interested in",
  distance and age filters, DP like toggle, swipe left/right and profile visit.
- **Feed** — cursor-paginated posts, likes (optimistic + realtime
  `post:like-updated`), post detail with likers sheet, and photo upload through
  `POST /api/post`.
- **People search** — debounced `GET /api/users/search`, search history chips
  (`/api/search`), clear-one / clear-all.
- **Chats** — conversation list with unread badges and last message/status,
  realtime chat window: send text and images, replies, reactions, edit, delete,
  typing indicator, delivered/read ticks, older-message pagination. Sends made
  while the socket is still connecting are queued and flushed on reconnect, and
  a message that never reaches the server flips to "Not sent · tap to retry"
  instead of spinning forever. A banner shows when the connection is down.
- **Notifications** — realtime notifications with seen/read bookkeeping,
  unread filter, tap-to-open post or profile.
- **System notifications (sound + heads-up)** — incoming messages and activity
  raise a real Android notification through `flutter_local_notifications`, with
  tap-to-open routing (chat, profile, notifications). Android 13+ asks for the
  notification permission on first launch. These are raised by the live socket
  while the process is alive; they are **not** push notifications, so nothing
  arrives after Android kills the app (that needs FCM/OneSignal).
- **Loading skeletons** — every data screen (explore, feed, chats,
  notifications, search, profiles, post detail, chat) shows a shimmer
  placeholder shaped like its content while the first load runs.
- **Profiles** — own profile with post grid and DP likes, other users' profiles
  with like + "Message" (creates or reuses the conversation), full-screen image
  viewer with save-to-device.
- **Settings** — account card, profile-view notification toggle (the only real
  setting on the web too), privacy/preference switches and logout.
- Real-time layer mirrors `SocketInitializer.js`: `register`, online-user
  snapshot, unread counts, delivery acks and notification toasts.

## Project layout

```
lib/
  app_bootstrap.dart          # GetX dependency graph (repos + session controllers)
  core/                       # config, http client, cookies, socket, theme, widgets
  data/models | repositories  # JSON models and one repository per API area
  modules/                    # feature folders: auth, explore, feed, chats, ...
  routes/                     # route names + GetPage table
```

State management is GetX for everything (controllers, reactive state,
navigation, DI). Icons are Material Icons plus a small painted `GoogleLogo`, so
there is no icon-font dependency.

## Running

The app needs the backend running (`npm run dev` / `node server.js`) and a
reachable base URL:

```bash
# Android emulator (10.0.2.2 is the host machine's localhost)
flutter run

# Physical phone on the same Wi-Fi / any host
flutter run --dart-define=API_BASE_URL=http://192.168.1.5:3000

# Release build
flutter build apk --release
```

The server address can also be changed at runtime from the button on the login
screen (saved with `SharedPreferences`).

## Google Sign-In setup (one-time)

1. In Google Cloud Console create (or reuse) the OAuth **Web** client the web app
   already uses. The backend returns its id on `GET /api/auth/google`, and the app
   uses it as the `serverClientId`, so no id needs to be shipped in the app.
2. Create an **Android** OAuth client with package name `com.dateish.dateish_app`
   and the signing SHA-1 of the build you run:

   ```bash
   cd android && ./gradlew signingReport
   ```

   Add the SHA-1 both for the debug keystore and, if you ship a release build,
   for your release keystore (package name must match exactly).
3. Restart the app and use "Continue with Google".

Without step 2 Google returns no ID token and the app shows a message telling you
to add the SHA-1.

## Notifications

`lib/core/notifications/local_notifications.dart` owns the channels
(`dateish_messages`, `dateish_alerts`). It needs two server-side fields that
this repo's `server.js` now adds to `message:send` payloads (`senderName`,
`senderUsername`, `senderImage`); restart the backend after pulling so
notification titles and tap-routing show the sender. Without them the app falls
back to a generic title and opens the chat list.

Background delivery relies on the socket staying alive. Android may pause the
process after a while; on resume the app reconnects, re-registers and refreshes
both badges, so nothing is silently lost while it is open again.

## Checks

```bash
flutter analyze   # no issues
flutter test      # boots the real dependency graph and renders login + signup
flutter build apk --debug
```

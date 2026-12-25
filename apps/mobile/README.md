# mobile

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Online "مين الكاذب" game

The liar game opens as a local HTML asset in a 75%-height WebView. It reads
`roomId`, `userId`, `userName`, and `avatar` from the page URL and uses Firebase
Realtime Database plus anonymous Firebase Authentication to synchronize the
lobby, round phases, and votes. The secret word and liar role are stored in a
separate database path; do not make that path publicly readable. The embedded
native WebView is currently Android-only.

The online audio-riddle game uses the same embedded page and Firebase project.
The host starts each question, buzzers are queued by server timestamp, and the
host validates each answer and updates scores. Only the active player can submit
an answer; host-only game state and private answer records are protected by
`database.rules.json`. The bundled bank contains 200 questions: the eight
sample riddles, 32 capital questions, 32 science questions, and 128 arithmetic
questions.

The online Mafia game supports 6–12 players with private roles, timed night,
discussion, and voting phases, and host-controlled round resolution. Role
assignments and private investigation results are stored separately and
restricted by the Firebase rules; only the host can advance phases and publish
the result. The host can start a new round after the results are revealed.

The online Ludo game supports 2 or 4 seats, synchronized dice and piece
movement through Firebase, safe cells, captures, 6 and capture bonus turns,
and optional AI-filled seats for a 2-player match. The match state is host
controlled while players submit roll or move actions through protected
Firebase paths.

An AMIR CHAT Firebase project has been provisioned as
`amir-chat-games-2026-12-14`. Anonymous Authentication is enabled, the default
Realtime Database is in `europe-west1`, and the repository's
`database.rules.json` has been deployed. The Firebase web configuration is
included as a public client configuration; it is not a service-account
credential.

To republish the database rules and Auth provider settings:

```powershell
firebase deploy --only database,auth --project amir-chat-games-2026-12-14
```

The first authenticated player to initialize a game room becomes its host;
only that host can change game phases or reveal the result. Firebase web API
keys identify a project; protect the database with rules and never put
service-account credentials in the app.

The complete, deployable rules for both games are maintained in
`database.rules.json`; keep game state and private answer records protected
when modifying them.

Build-time `FIREBASE_*` values can override the default public client
configuration when migrating to another Firebase project.

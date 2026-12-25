# AI Student Assistant

A responsive Flutter study chat with Firebase Authentication and per-student
Firestore chat history. Appearance, favorite answers, and text size are saved
locally on the device.

## Firebase setup

1. Enable **Email/Password** under **Authentication > Sign-in method**.
2. Create a Cloud Firestore database.
3. Publish the rules in [`firestore.rules`](firestore.rules) in Firebase
   Console or deploy them with the Firebase CLI. The rules limit each signed-in
   student to their own chat documents and messages.
4. Use the Firebase options in `lib/firebase_config.dart` for web and the
   generated Android configuration. Replace them when using a different
   Firebase project.

Passwords are handled only by Firebase Authentication and are never written to
Firestore.

## AI streaming endpoint

The app streams responses from an OpenAI-compatible
`/v1/chat/completions` endpoint. Configure the complete endpoint URL and model
when running the app:

```sh
flutter run --dart-define=AI_API_URL=https://your-ai-proxy.example/v1/chat/completions --dart-define=AI_MODEL=your-model
```

For local testing only, an API key can be supplied with
`--dart-define=AI_API_KEY=...`. Do not ship a private provider key in a mobile
or web client; put it behind an authenticated server-side proxy. Without
`AI_API_URL`, the app displays a configuration error and still allows chat
history and other offline UI features.

The request includes the selected subject, study mode, and recent conversation
context. The endpoint must return Server-Sent Events containing
OpenAI-compatible `choices[0].delta.content` chunks.

## Run and test

From this directory:

```sh
flutter pub get
flutter run
flutter test
```

## Features

- Firebase account creation, sign-in, and sign-out with readable errors.
- Light/dark themes, per-device favorite answers, and adjustable message text.
- Confirmed conversation clearing, copyable answers, timestamps, and suggested
  questions.
- Streaming responses with request progress, retry/edit controls, subject and
  study-mode selection, and current-chat search.
- Responsive chat and history layouts, with signed-in Firestore history
  restored in message order after restarting the app.

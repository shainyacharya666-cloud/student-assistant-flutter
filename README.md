# AI Student Assistant

Flutter app for students with Firebase Authentication and an AI study assistant.

## Firebase setup

Enable **Email/Password** in Firebase Console under **Authentication > Sign-in
method**. The app signs in and creates accounts with Firebase Authentication;
passwords are never saved in Cloud Firestore.

The web client uses the Firebase options in `lib/firebase_config.dart`. Android
uses the Firebase configuration generated for this app. When using another
Firebase project, replace these values with that project's configuration.

## Run

From this directory, run:

```sh
flutter pub get
flutter run
```

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

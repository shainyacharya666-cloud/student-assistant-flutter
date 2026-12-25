import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

Future<FirebaseApp> initializeFirebase() => Firebase.initializeApp(
  // Web needs explicit options; Android loads them from google-services.json.
  options: kIsWeb
      ? const FirebaseOptions(
          apiKey: "AIzaSyCoklLrvNtYN8qsmDt92gXOT6iEV5p6P-c",
          authDomain: "ai-student-assistant-d4e1f.firebaseapp.com",
          projectId: "ai-student-assistant-d4e1f",
          storageBucket: "ai-student-assistant-d4e1f.firebasestorage.app",
          messagingSenderId: "268941578684",
          appId: "1:268941578684:web:a71d502edd4b850c891bb9",
          measurementId: "G-1SVF4WE6BN",
        )
      : null,
);

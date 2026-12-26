# M3 Shoes Store — Installation & Deployment Guide

**Author:** NGY David | **Major:** Information Technology Engineering  
**Firebase Project ID:** `smart-shoe-store-92523`

---

## 1. Development Environment Requirements
- **OS:** macOS (Apple Silicon M1/M2/M3 or Intel), Windows, or Linux (macOS + Xcode required for iOS builds)
- **Flutter SDK:** 3.x (verified on Flutter 3.50.1 / Dart 3.14.0)
- **IDE:** VS Code (with Flutter & Dart extensions) or Android Studio
- **Android Builds:** Android SDK + OpenJDK 17
- **iOS Builds (macOS):** Xcode + CocoaPods
- **Web Builds:** Google Chrome
- **Cloud CLI:** Node.js 18+, `firebase-tools`, and `flutterfire_cli`

Verify your local setup:
```bash
flutter doctor -v
```

## 2. Clone & Install Dependencies
```bash
git clone https://github.com/vidtsugikuni/Smart-Shoes-Store.git
cd Smart-Shoes-Store
flutter pub get
```

## 3. Firebase Configuration
1. Log in to Firebase CLI:
   ```bash
   firebase login
   ```
2. Generate `lib/firebase_options.dart`, `android/app/google-services.json`, and `ios/Runner/GoogleService-Info.plist`:
   ```bash
   flutterfire configure --project=smart-shoe-store-92523
   ```
3. In Firebase Console (`https://console.firebase.google.com/project/smart-shoe-store-92523`):
   - Enable **Authentication → Sign-in method → Email/Password**.
   - Ensure **Cloud Firestore** `(default)` native database is created.
   - To enable direct file uploads to Cloud Storage: open **Storage** in Firebase Console, click **Get Started**, and follow the bucket setup prompt.
4. Deploy security rules & indexes:
   ```bash
   firebase deploy --only firestore
   firebase deploy --only storage
   ```

## 4. Promote an Admin Account
Self-registration creates accounts with `role: "customer"` by design (`firestore.rules`). To grant Admin Dashboard access:
1. Register or locate the account in **Firebase Console → Authentication → Users** and copy its UID.
2. Open **Cloud Firestore → `users/{uid}`** and set `role` to `"admin"` (string).

## 5. Run Locally
```bash
# Mobile (Android Emulator / iOS Simulator / Connected Device)
flutter run

# Flutter Web (Customer Storefront & Admin Dashboard)
flutter run -d chrome
```

## 6. Automated Verification & Production Builds
```bash
# Format & static analysis
dart format --output=none --set-exit-if-changed lib test
flutter analyze

# Unit & widget test suite
flutter test

# Production builds
flutter build web --release
flutter build apk --release
flutter build ios --release --no-codesign   # macOS only
```

## 7. Deploy to Firebase Hosting
```bash
firebase deploy --only hosting --project smart-shoe-store-92523
```
Live URLs:
- **Customer Storefront:** https://smart-shoe-store-92523.web.app
- **Admin Dashboard:** https://smart-shoe-store-92523.web.app/#/admin-login

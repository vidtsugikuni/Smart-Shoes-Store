# M3 Shoes Store — Installation & Deployment Guide

**Author:** NGY David | **Major:** Information Technology Engineering  
**Firebase Project ID:** `smart-shoe-store-92523`

---

## 1. Development Environment Requirements
- **OS:** macOS (Apple Silicon M1/M2/M3 or Intel), Windows, or Linux (macOS + Xcode required for iOS builds)
- **Flutter SDK:** 3.x (verified on Flutter 3.50.1 / Dart 3.14.0)
- **IDE:** VS Code (with Flutter & Dart extensions) or Android Studio
- **Android Builds:** Android SDK + OpenJDK 21 or 25 (AGP 9.3.1 requires JDK 21+ for release lint; pass `GRADLE_OPTS="-Dorg.gradle.java.home=<JDK21_OR_25>"` if Flutter's `jdk-dir` is set to JDK 17)
- **iOS Builds (macOS):** Xcode 26+ (Swift Package Manager) + CocoaPods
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

## 3. Firebase Configuration & Regenerating `lib/firebase_options.dart`

> **Security Note:** `lib/firebase_options.dart` is intentionally excluded from Git and the submission ZIP via `.gitignore`. Regenerate it locally in two commands before running or building the app:

1. Install the FlutterFire CLI (one-time) and log in to Firebase CLI:
   ```bash
   dart pub global activate flutterfire_cli
   firebase login
   ```
2. Regenerate `lib/firebase_options.dart`, `android/app/google-services.json`, and `ios/Runner/GoogleService-Info.plist` for project `smart-shoe-store-92523`:
   ```bash
   flutterfire configure --project=smart-shoe-store-92523 --platforms=android,ios,web
   ```
   Verify that `storageBucket` in `lib/firebase_options.dart` is `smart-shoe-store-92523.firebasestorage.app`.
3. In Firebase Console (`https://console.firebase.google.com/project/smart-shoe-store-92523`) on the **Spark (Free) plan** (no credit card required):
   - Enable **Authentication → Sign-in method → Email/Password**.
   - Ensure **Cloud Firestore** `(default)` native database is created.
   - Deploy Firestore security rules & indexes:
     ```bash
     firebase deploy --only firestore
     ```
4. **Cloudinary Free Image Storage & Secure Signing Backend (No Credit Card Required):**
   - Create a free account at [cloudinary.com](https://cloudinary.com/users/register_free) and note your **Cloud Name**, **API Key**, and **API Secret**.
   - Deploy `cloudinary_signer/` on **Vercel Hobby Free** (no credit card) or **Render Free** — see `cloudinary_signer/README.md` for step-by-step setup.
   - Set these server-side environment variables in Vercel/Render (never put secrets in Flutter):
     - `CLOUDINARY_CLOUD_NAME`
     - `CLOUDINARY_API_KEY`
     - `CLOUDINARY_API_SECRET`
     - `FIREBASE_SERVICE_ACCOUNT_JSON`
   - Run Flutter with your public Cloud Name and signer HTTPS URL:
     ```bash
     flutter run -d chrome \
       --dart-define=CLOUDINARY_CLOUD_NAME=your_cloud_name \
       --dart-define=CLOUDINARY_SIGNER_URL=https://your-signer.vercel.app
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

# Unit, widget & Cloudinary signer RBAC test suites
flutter test
node --test cloudinary_signer/test/signer.test.mjs

# Production builds
flutter build web --release
flutter build apk --release                   # Requires JDK 21+ for AGP 9.3.1
flutter build ios --release --no-codesign     # macOS only (run `flutter clean` first if Finder wrote `.DS_Store` into build caches)
```

## 7. Deploy to Firebase Hosting
```bash
firebase deploy --only hosting --project smart-shoe-store-92523
```
Live URLs:
- **Customer Storefront:** https://smart-shoe-store-92523.web.app
- **Admin Dashboard:** https://smart-shoe-store-92523.web.app/#/admin-login

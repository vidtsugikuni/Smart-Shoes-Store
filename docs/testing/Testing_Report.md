# M3 Shoes Store — Quality Assurance & Testing Report

**Project:** M3 Shoes Store (Smart Shoe Store — Step in Style)  
**Author:** NGY David (Information Technology Engineering)  
**Date:** December 26, 2026  
**Environment:** macOS 26.1 (darwin-arm64), Flutter 3.50.1, Dart 3.14.0

---

## 1. Automated Verification Summary

| Check | Command | Result |
| :--- | :--- | :--- |
| Code Formatting | `dart format --output=none --set-exit-if-changed lib test` | **PASS** (61 files, 0 formatting issues) |
| Static Analysis | `flutter analyze` | **PASS** (0 errors, 0 warnings, 0 lints) |
| Flutter Unit & Widget Tests | `flutter test` | **PASS** (**30 / 30** tests passed — includes Cloudinary upload, delete, RBAC & model compatibility) |
| Cloudinary Signer Backend RBAC Tests | `node --test cloudinary_signer/test/signer.test.mjs` | **PASS** (**6 / 6** tests passed — 401 unauth, 403 customer product/category block, SHA-1 sign, owner profile, path traversal, signed delete) |
| Firestore & Storage Rules (Live Emulator) | `firebase emulators:exec --only auth,firestore,storage` | **PASS** (**20 / 20** live permission tests passed: 9 Firestore + 11 Storage) |
| Firestore Rules Deployment | `firebase deploy --only firestore --project smart-shoe-store-92523` | **PASS** (Compiled & released on Spark Free plan) |
| Media Storage Backend | Cloudinary Free + `cloudinary_signer/` (Vercel/Render Free) | **CODE & TESTS VERIFIED** (Manual setup required: set Cloud Name & deploy `cloudinary_signer/` env vars; zero Blaze billing needed) |
| Flutter Web Release Build | `flutter build web --release` | **PASS** (`build/web`, 50.5s, icons tree-shaken 99.0%+) |
| Android APK Release Build | `GRADLE_OPTS="-Dorg.gradle.java.home=.../ms-25.0.4/Contents/Home" flutter build apk --release` | **PASS** (`build/app/outputs/flutter-apk/app-release.apk`, **60.1 MB**, 81.4s) |
| iOS Release Build (`--no-codesign`) | `flutter build ios --release --no-codesign` | **PASS** (`build/ios/iphoneos/Runner.app`, **43.0 MB**, 338.7s) |

> **Build Toolchain Notes:**
> - **Android APK:** AGP 9.3.1's `lintVitalAnalyzeRelease` requires JDK 21+ (`java.util.List.removeLast()`). Because Flutter's `jdk-dir` was set to OpenJDK 17, passing `GRADLE_OPTS="-Dorg.gradle.java.home=<JDK25>"` resolved the lint crash cleanly without modifying global Flutter settings.
> - **iOS Release:** An initial build failed in Xcode 26.2 with `The signature of "grpc.xcframework" cannot be verified.` Root-cause inspection (`codesign -dvvv` + `ls -la`) proved Google's signing certificate (`EQHXZ8M8AV`) was valid (`2024–2029`), but macOS Finder had written an unsealed `.DS_Store` file inside the cached `build/ios/SourcePackages/artifacts/grpc-binary/grpc/grpc.xcframework/` bundle. Running `flutter clean && flutter pub get` restored pristine SwiftPM artifacts and `flutter build ios --release --no-codesign` succeeded cleanly (`Runner.app`, 43.6 MB) with signature verification intact.

---

## 2. Automated Test Suite Breakdown (`test/widget_test.dart` — 30 Tests + 6 Signer Tests)

### A. Models & Serialization (5 Tests)
1. `AppUser round-trip fromMap/toMap` — PASS
2. `ShoeCategory round-trip fromMap/toMap` — PASS
3. `ShoeProduct discount calculation` — PASS
4. `StoreOrder round-trip fromMap/toMap` — PASS
5. `StoreOrder serializes ABA payment fields and KHQR payload` (includes `BankPaymentSettings` & CRC-16 payload verification) — PASS

### B. Business Logic, Providers & Storage Validation (6 Tests)
6. `CartProvider calculates delivery fee and discount thresholds` (\$80 free shipping, \$150 10% VIP discount) — PASS
7. `ProductProvider filters by search, category, and price` (plus brand filter & `relatedTo`) — PASS
8. `CartTotals applies STEP10, FREESHIP, SMART20 and restock works` — PASS
9. `CartProvider enforces stock limit and OrderProvider handles Buy Now` (preserves saved cart items) — PASS
10. `StorageService validates allowed image types, size limit, and URLs` (JPG/JPEG/PNG/WebP ≤ 5 MB; rejects PDF & >5 MB) — PASS
11. `CartTotals SMART20 threshold and cancellation stock restoration` (rejects SMART20 below \$100; restores stock on valid cancel; blocks double-cancel) — PASS

### C. Customer UI & Workflow Widget Tests (11 Tests)
12. `OnboardingScreen renders slides and advances` — PASS
13. `LoginScreen shows Smart Shoe Store and validation` — PASS
14. `ProductCard adds item to CartProvider on quick-add tap` — PASS
15. `CartScreen displays totals and updates quantity` — PASS
16. `ProductDetailScreen allows selecting quantity and Buy Now` — PASS
17. `CheckoutScreen places order, decrements stock, shows success` (COD flow) — PASS
18. `CheckoutScreen completes ABA Bank and ACLEDA KHQR flow` (ABA KHQR modal, `Awaiting Verification`) — PASS
19. `ThemeProvider toggles LoginScreen into Dark Mode` — PASS
20. `CheckoutScreen applies STEP10 promo chip to Order Summary` — PASS
21. `CheckoutScreen completes ACLEDA Bank KHQR flow without auto-paid` (verifies KHR conversion, `ACLEDA-` ref, never auto-marked `Paid`) — PASS
22. `OrdersScreen cancels Pending order and restores product stock` — PASS

### D. Admin UI, Profile & Role-Based Security Widget Tests (4 Tests)
23. `AdminDashboardScreen shows KPIs, bank verification alert, and quick restock` (+10 Stock verified) — PASS
24. `AdminOrdersScreen updates order status and payment verification status` (`Pending -> Processing`, `Awaiting Verification -> Paid`) — PASS
25. `ProfileScreen toggles Dark Mode and displays user profile` — PASS
26. `AppRouter blocks customer from /admin and redirects to /admin-login` — PASS

### E. Cloudinary Signed Upload, Deletion & Model Compatibility Tests (4 Flutter + 6 Backend)
27. `Models preserve Cloudinary public IDs alongside legacy external URLs` — PASS
28. `StorageService performs backend-signed Cloudinary upload with progress` — PASS
29. `StorageService blocks unauthenticated and unauthorized 403 uploads` — PASS
30. `StorageService deletes Cloudinary assets via backend and ignores external URLs` — PASS
31–36. `cloudinary_signer/test/signer.test.mjs` (401 unauth, 403 non-admin product/category, valid SHA-1 admin signing, customer own-profile vs cross-user 403, path traversal 400, signed delete & mismatched folder 403) — **6 / 6 PASS**

---

## 3. Defects Found & Fixed During QA Testing

| ID | Defect Discovered | Root Cause | Resolution & Verification |
| :--- | :--- | :--- | :--- |
| QA-01 | Cancelling a `Pending` order did not restore product stock | `OrderProvider.cancelOrder` only called `updateStatus` without incrementing `products/{id}.stock` | Implemented atomic `FirestoreService.cancelOrder` transaction + `ProductProvider.incrementLocalStock` + bounded restoration rule in `firestore.rules`; verified in tests #11 & #22. |
| QA-02 | Double-tapping Checkout could open duplicate KHQR dialogs / orders | `_submitting` was not guarded before async `BankPaymentDialog.show` | Added `_awaitingPaymentDialog` + `_submitting` guards in `CheckoutScreen._placeOrder` without blocking background UI animation; verified in tests #18 & #21. |
| QA-03 | Horizontal overflow (82 px) in `AdminDashboardScreen` alert banner on narrow screens | Unwrapped `Text` inside `Row(mainAxisSize: MainAxisSize.min)` | Wrapped alert `Text` in `Flexible` and Low Stock header in `Expanded`; verified in test #23. |
| QA-04 | Horizontal overflow (16 px) in `BankPaymentDialog` for long ACLEDA account numbers | `Spacer()` squeezed `value` text in `_accountCopyRow` | Replaced `Spacer()` with `Expanded(child: Text(..., overflow: TextOverflow.ellipsis))`; verified in test #21. |
| QA-05 | `StorageService` silently forced unknown extensions to `.jpg` and lacked size/progress/deletion | Missing validation & `snapshotEvents` handling | Added strict JPG/JPEG/PNG/WebP + 5 MB validation, progress callbacks, thumbnail previews, Replace/Remove UI, and `deleteImageByUrl`; verified in test #10. |
| QA-06 | `firestore.rules` allowed creating orders with arbitrary `paymentStatus` | `orders/{id}` create rule did not restrict `paymentStatus` | Restricted customer order creation strictly to `paymentStatus in ['Unpaid', 'Awaiting Verification']`, preventing self-marked `Paid` orders; validated & deployed. |
| QA-07 | Unresolved Git merge conflict markers in `README.md` & tracked `.DS_Store` files | Prior rebase conflict left markers in `README.md` | Rewrote `README.md` cleanly, updated `.gitignore`, and untracked `.DS_Store`/IDE files via `git rm --cached`. |
| QA-08 | iOS build failed: `The signature of "grpc.xcframework" cannot be verified.` | macOS Finder wrote an unsealed `.DS_Store` file into cached `build/ios/SourcePackages/artifacts/grpc-binary/grpc/grpc.xcframework/` | Cleared corrupted build cache with `flutter clean && flutter pub get`; Xcode 26.2 verified Google's genuine signature and built `Runner.app` (43.6 MB) cleanly. |

---

## 4. Live Firebase Emulator Security Rules Verification (20 / 20 Passed)

Executed locally against `firestore.rules` and `storage.rules` using `firebase emulators:exec --only auth,firestore,storage` (zero production impact):

- **Cloud Firestore Rules (9 / 9 PASS):** Customer signup with `role='customer'` allowed; customer signup with `role='admin'` denied (403); role escalation `customer -> admin` denied (403); reading another user's profile denied (403); modifying product price denied (403); creating order self-marked `Paid` denied (403); creating bank order with `Awaiting Verification` allowed; reading another customer's order denied (403); admin verifying payment to `Paid` allowed.
- **Firebase Storage Rules (11 / 11 PASS):** Admin upload valid JPEG to `products/{id}/{img}` allowed; admin upload `application/pdf` denied (403); public unauthenticated read of product image allowed; unauthenticated upload to `products/` denied (403); customer upload and delete on `products/` denied (403); admin replace (WebP) and delete of product image allowed; customer upload to own `users/{uid}/profile/` allowed; unauthenticated read of profile avatar denied (403); cross-user upload to another customer's profile denied (403).

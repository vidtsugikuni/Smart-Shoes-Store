# M3 Shoes Store (Smart Shoe Store — Step in Style)

<p align="center">
  <img src="assets/images/app_logo.png" alt="M3 Shoes Store Logo" width="128" />
</p>

A full-stack **Mobile E-Commerce and Inventory Management System** built with **Flutter 3.x**, **Dart**, **Provider**, **Material Design 3**, and **Firebase** (Authentication, Cloud Firestore, Firebase Storage, and Firebase Hosting). The repository delivers both the **Customer Mobile/Web Storefront** and the **Admin Web Dashboard** from one clean-architecture codebase.

---

## 1. Project Overview

**M3 Shoes Store** (*Smart Shoe Store — Step in Style*) enables footwear retailers to sell shoes online across Android, iOS, and Web while keeping inventory, pricing, customer orders, and local Cambodian bank transfers synchronized in real time via Cloud Firestore.

- **Primary Brand Color:** `#6C3EF4` (Purple)
- **Secondary Accent:** `#8E5CFF` (Violet)
- **Light Background:** `#F8F6FF` | **Dark Mode Background:** `#0F0B1E`

---

## 2. Problem Statement

Small and medium shoe retailers commonly rely on chat messages, paper receipts, or manual spreadsheets to track stock and customer orders. This causes:

1. **Overselling & Stock Mismatches:** Sizes and quantities are not decremented atomically when orders are placed.
2. **Slow Order & Payment Verification:** Customers cannot easily track order progress or submit structured transfer references for **ABA Bank** and **ACLEDA Bank** KHQR payments.
3. **Disconnected Storefront & Inventory Tools:** Updating prices, photos, categories, and order statuses requires separate systems instead of one unified real-time platform.

---

## 3. Project Objectives

1. Build a responsive **Material Design 3** mobile and web shoe shopping application with Light Mode and Dark Mode.
2. Provide **atomic inventory control** during checkout and valid order cancellation using Cloud Firestore transactions.
3. Support **Cash On Delivery (COD)** as well as **ABA Bank** and **ACLEDA Bank** KHQR checkout with manual administrator verification.
4. Provide a role-protected **Flutter Web Admin Dashboard** with sales charts, low-stock alerts, product/category management, Firebase Storage image uploads, and order fulfillment tools.
5. Enforce strict **role-based security rules** in Cloud Firestore and Firebase Storage.

---

## 4. Main Features

### Customer Application (Android, iOS & Web)
- **Splash & Onboarding:** Branded logo animation and 4-slide store introduction.
- **Authentication & Guest Mode:** Email/Password registration, Login with **Remember Me** and **Forgot Password**, plus **Browse Store as Guest**.
- **Home & Discovery:** Search bar, auto-playing promotional banner slider, accepted payments strip, Categories strip, **Shop by Brand** filter chips, New Arrivals, Popular Products, and Featured grid.
- **Catalog Search & Filtering:** Keyword search, Category filter, Brand filter, Price range filter, and Sorting (`Featured`, `Price Low-High`, `Price High-Low`, `Top Rated`, `Newest`).
- **Product Detail:** Multi-image gallery with **tap-to-zoom** (`InteractiveViewer`), EU size & color selection, live stock badges, customer reviews (read & submit), **You Might Also Like** recommendations, **Add to Cart**, and **Buy Now**.
- **Shopping Cart & Rewards:** Stock-capped quantity stepper, Firestore cart sync, and live progress bar toward **FREE Shipping (\$80+)** and **10% VIP Discount (\$150+)**.
- **Checkout & Promo Codes:** Shipping validation, promo codes (`STEP10`, `FREESHIP`, `SMART20`), duplicate-submission protection, and selectable **Cash On Delivery**, **ABA Bank (KHQR / ABA Pay)**, and **ACLEDA Bank (KHQR / ToanChet)** with USD/KHR conversion and reference submission.
- **Order Tracking & Profile:** 4-step fulfillment timeline (`Pending` → `Processing` → `Shipping` → `Delivered`), **Cancel Pending Order** (with automatic stock restoration), **Buy Again**, Profile editor, Saved Favorites, and **Dark Mode** switch.

### Admin Web Dashboard (`/#/admin-login`)
- **Role-Guarded Access:** Enforces `users/{uid}.role == 'admin'` in both `GoRouter` and Firestore rules.
- **Analytics Overview:** KPI cards (Total Customers, Total Products, Total Orders, Total Revenue), 6-month `fl_chart` **Sales Analytics** & **Monthly Orders** charts, **Pending Bank Payments** alert banner, and **Low Stock Inventory Alerts** with one-click **+10 Stock** restock.
- **Product Management:** Add/Edit/Delete products, multiple image uploads to **Firebase Storage** (JPG/JPEG/PNG/WebP ≤ 5 MB) with previews, replace/remove controls, upload progress indicator, plus external URL support.
- **Category & Customer Management:** Category CRUD with live product counts; searchable customer directory with order counts.
- **Order & Payment Management:** Update order status (`Pending` → `Processing` → `Shipping` → `Delivered` / `Cancelled` with stock restoration) and payment verification status (`Unpaid`, `Awaiting Verification`, `Paid`, `Refunded`).
- **Settings & Security:** Live ABA & ACLEDA merchant account editor (`settings/payments`), secure **Change Password** & **Send Reset Email** tools, Dark Mode toggle, and one-click sample catalog seeder.

---

## 5. Technologies Used

| Layer | Technology |
| :--- | :--- |
| **Framework & Language** | Flutter 3.x (`3.50.1`), Dart (`3.14.0`), Material Design 3 |
| **State Management** | `provider` (`AuthProvider`, `ProductProvider`, `CategoryProvider`, `CartProvider`, `OrderProvider`, `ThemeProvider`) |
| **Routing** | `go_router` with declarative Customer & Admin role guards |
| **Backend Services** | Firebase Authentication, Cloud Firestore, Firebase Storage, Firebase Hosting |
| **Charts & Media** | `fl_chart`, `cached_network_image`, `image_picker`, `intl`, `uuid` |

---

## 6. System Architecture

![System Architecture Diagram](docs/diagrams/01_system_architecture.png)

Additional architecture, UML, ERD, Sequence, Activity, State, and DFD diagrams (editable `.drawio`, `.svg`, `.png`, and `.mmd`) are stored in [docs/diagrams/](docs/diagrams/).

---

## 7. Folder Structure

```text
smart_shoe_store/
├── assets/images/app_logo.png     # Official brand logo asset
├── lib/
│   ├── main.dart                  # Firebase initialization & MultiProvider root
│   ├── app.dart                   # MaterialApp.router with Light/Dark themeMode
│   ├── config/                    # Material 3 themes & CloudinaryConfig (zero secrets)
│   ├── core/
│   │   ├── constants/             # AppColors, AppConstants, PaymentMethods (KHQR)
│   │   ├── errors/                # AppException & Firebase error mapping
│   │   └── widgets/               # GradientButton, EmptyState, SectionHeader
│   ├── models/                    # AppUser, ShoeCategory, ShoeProduct, CartItem, StoreOrder
│   ├── providers/                 # Auth, Category, Product, Cart, Order, Theme providers
│   ├── routes/app_router.dart     # Role-guarded GoRouter navigation
│   ├── services/                  # AuthService, FirestoreService, StorageService (Cloudinary), SeedService
│   ├── screens/                   # Splash, Onboarding, Auth & Customer storefront screens
│   ├── admin/                     # Admin Login, Shell, Dashboard, Products, Categories, Orders, Customers, Settings
│   ├── widgets/                   # AppLogo, ProductCard, BannerSlider, BankPaymentDialog, StatusBadge, ThemeToggleButton
│   └── utils/                     # Formatters, Validators, SampleData
├── cloudinary_signer/             # Free-tier (Vercel/Render) Firebase-verified Cloudinary signer & delete backend
├── test/widget_test.dart          # 30 automated unit & widget tests
├── docs/                          # Diagrams, Final Report, Presentation, Defense Q&A, Manuals, Screenshots
├── firestore.rules                # Cloud Firestore role-based & transaction security rules
├── storage.rules                  # Reference Storage rules (production media uses Cloudinary Free)
├── firebase.json                  # Hosting & Firestore configuration
└── pubspec.yaml
```

---

## 8. Installation Instructions

### Prerequisites
- Flutter 3.x & Dart 3.x (`flutter doctor -v`)
- Android Studio (Android SDK) and/or Xcode (for iOS on macOS)
- Google Chrome (for Flutter Web)
- Firebase CLI (`npm install -g firebase-tools`) & FlutterFire CLI (`dart pub global activate flutterfire_cli`)

### Install Dependencies
```bash
git clone https://github.com/vidtsugikuni/Smart-Shoes-Store.git
cd Smart-Shoes-Store
flutter pub get
```

---

## 9. Firebase (Spark Free) & Cloudinary Setup

1. Authenticate and link your Firebase project (`smart-shoe-store-92523` on the **Spark Free plan** — no credit card required):
   ```bash
   firebase login
   flutterfire configure --project=smart-shoe-store-92523 --platforms=android,ios,web
   ```
   *(Note: `lib/firebase_options.dart` is ignored in `.gitignore` so project-specific configuration stays outside public version control.)*
2. Enable **Authentication (Email/Password)** and **Cloud Firestore** in Firebase Console, then deploy Firestore rules:
   ```bash
   firebase deploy --only firestore
   ```
3. **Cloudinary Free Plan + Secure Signer Backend (Zero Credit Card, Zero Secrets in Flutter):**
   - Create a free account at [cloudinary.com](https://cloudinary.com/users/register_free) and note your **Cloud Name**, **API Key**, and **API Secret**.
   - Deploy [`cloudinary_signer/`](cloudinary_signer/README.md) to **Vercel Hobby Free** (no credit card) or **Render Free** with environment variables `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`, and `FIREBASE_SERVICE_ACCOUNT_JSON`.
   - Run Flutter with your public Cloud Name and signer HTTPS URL:
     ```bash
     flutter run -d chrome \
       --dart-define=CLOUDINARY_CLOUD_NAME=your_cloud_name \
       --dart-define=CLOUDINARY_SIGNER_URL=https://your-signer.vercel.app
     ```
4. Create an administrator account by registering a user and setting `role: "admin"` on `users/{uid}` in Cloud Firestore Console (self-registration enforces `role: "customer"`).

---

## 10. Database Structure

Cloud Firestore collections and subcollections implemented in the project:

| Path | Purpose | Key Fields |
| :--- | :--- | :--- |
| `users/{uid}` | Customer & Admin profiles | `name`, `email`, `phone`, `role`, `address`, `photoUrl`, `photoPublicId`, `favoriteIds[]` *(embedded)*, `totalOrders`, `createdAt` |
| `categories/{categoryId}` | Footwear categories | `name`, `icon`, `imageUrl`, `imagePublicId`, `description`, `sortOrder`, `active` |
| `products/{productId}` | Shoe catalog & inventory | `name`, `description`, `brand`, `categoryId`, `price`, `originalPrice`, `images[]`, `imagePublicIds{}` *(Cloudinary IDs)*, `sizes[]`, `colors[]`, `stock`, `rating`, `reviewCount`, `reviews[]` *(embedded)*, `isNewArrival`, `isPopular`, `featured`, `active` |
| `cart/{uid}/items/{itemKey}` | Per-user synced cart *(subcollection)* | `productId`, `productName`, `brand`, `image`, `price`, `size`, `color`, `quantity`, `updatedAt` |
| `orders/{orderId}` | Customer orders & payments | `userId`, `customerName`, `phone`, `address`, `items[]` *(embedded)*, `subtotal`, `deliveryFee`, `discount`, `total`, `status`, `paymentMethod`, `paymentStatus`, `paymentReference`, `createdAt`, `updatedAt` |
| `settings/payments` | Store ABA & ACLEDA KHQR config | `abaAccountName`, `abaAccountNumber`, `abaKhqrId`, `acledaAccountName`, `acledaAccountNumber`, `acledaKhqrId`, `updatedAt` |

Cloudinary managed folder paths (signed via `cloudinary_signer/` after Firebase Auth + Firestore role verification):
- `m3_shoes_store/products/{productId}/{assetId}` (public CDN read, **admin-only** signed upload & delete, JPG/PNG/WebP ≤ 5 MB)
- `m3_shoes_store/categories/{categoryId}/{assetId}` (public CDN read, **admin-only** signed upload & delete, JPG/PNG/WebP ≤ 5 MB)
- `m3_shoes_store/users/{userId}/profile/{assetId}` (**owner or admin** signed upload & delete, JPG/PNG/WebP ≤ 5 MB)

---

## 11. Running the Customer Application

- **Android / iOS Emulator or Device:**
  ```bash
  flutter run
  ```
- **Customer Web Application (Chrome):**
  ```bash
  flutter run -d chrome
  ```
  Click **Browse Store as Guest** or sign in to shop.

---

## 12. Running the Admin Dashboard

- Launch Flutter Web (`flutter run -d chrome`) or open the live Admin URL:
  - **Admin Portal:** https://smart-shoe-store-92523.web.app/#/admin-login
- Sign in with an account whose Firestore `users/{uid}.role` is `"admin"`.

---

## 13. Testing Instructions

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
node --test cloudinary_signer/test/signer.test.mjs
```

See [docs/testing/Testing_Report.md](docs/testing/Testing_Report.md) for the full automated and manual QA test matrix.

---

## 14. Screenshots

| Customer Login | Customer Home (Mobile) | Categories | Dark Mode |
| :---: | :---: | :---: | :---: |
| ![Login](docs/screenshots/01_login_screen.png) | ![Home](docs/screenshots/04_customer_home_mobile.png) | ![Categories](docs/screenshots/06_categories_screen.png) | ![Dark Mode](docs/screenshots/12_customer_home_dark_mode.png) |

| Responsive Desktop Storefront | Admin Web Login |
| :---: | :---: |
| ![Desktop Home](docs/screenshots/05_customer_home_desktop.png) | ![Admin Login](docs/screenshots/10_admin_login_web.png) |

---

## 15. Live Demonstration Links

- **Live Customer & Storefront Website:** https://smart-shoe-store-92523.web.app
- **Live Admin Web Dashboard:** https://smart-shoe-store-92523.web.app/#/admin-login
- **GitHub Repository:** https://github.com/vidtsugikuni/Smart-Shoes-Store

---

## 16. Known Limitations

- **Bank Payment Verification:** ABA Bank and ACLEDA Bank KHQR transfers are confirmed via manual admin verification (`Awaiting Verification` → `Paid`) rather than automated live banking webhook APIs, which require registered business merchant contracts.
- **Cloudinary Signer Deployment:** Because Firebase Storage requires Blaze billing (credit card), media uploads use **Cloudinary Free + `cloudinary_signer/`**. Live device uploads require setting your public Cloudinary Cloud Name and deploying `cloudinary_signer/` on Vercel Hobby Free / Render Free with your server-side environment variables; existing external image URLs continue displaying immediately.
- **Single-Currency Display Base:** Prices are stored in USD and converted to KHR (`4,100 KHR/USD`) inside the KHQR payment dialog using a fixed display rate.

---

## 17. Future Improvements

- Real-time ABA PayWay / Bakong KHQR webhook integration for automatic payment confirmation.
- Firebase Cloud Messaging (FCM) push notifications for order status transitions.
- Server-side Cloud Functions for coupon validation, invoice PDF receipts, and inventory audit logs.
- Multi-language UI localization (English & Khmer) across all storefront and admin screens.

---

## 18. Author Information

- **Student Name:** NGY David
- **Major:** Information Technology Engineering
- **Project:** M3 Shoes Store — Mobile E-Commerce and Inventory Management System
- **GitHub:** https://github.com/vidtsugikuni

# M3 Shoes Store (Smart Shoe Store — Step in Style)

<p align="center">
  <img src="assets/images/app_logo.png" alt="M3 Shoes Store Logo" width="128" />
</p>

A full-stack **Mobile-Based Shoe Ordering, Inventory, and Delivery Management System** built with **Flutter 3.x**, **Dart**, **Provider**, **Material Design 3**, **Firebase** (Authentication, Cloud Firestore, Firebase Hosting), **Cloudinary Free** (signed media uploads), and a **Node.js / Vercel Hobby** trusted backend. One clean-architecture codebase powers the **Customer Mobile & Web Storefront**, the **Admin Web Dashboard**, and the **Delivery Driver Application**.

---

## 1. Project Overview

**M3 Shoes Store** (*Smart Shoe Store — Step in Style*) enables footwear retailers in Cambodia to sell sneakers across Android, iOS, and Web while keeping inventory, pricing, KHQR bank transfers, Cambodia delivery zones, live driver GPS tracking, and 6-digit OTP delivery confirmation synchronized in real time via Cloud Firestore.

- **Primary Brand Color:** `#6C3EF4` (Purple)
- **Secondary Accent:** `#8E5CFF` (Violet)
- **Light Background:** `#F8F6FF` | **Dark Mode Background:** `#0F0B1E`
- **Languages:** English (`EN`) and Khmer (`ខ្មែរ`) switcher + full Khmer Unicode address support

---

## 2. Problem Statement

Small and medium footwear retailers commonly rely on chat messages, paper receipts, or disconnected spreadsheets to track stock, payments, and couriers. This leads to:

1. **Overselling & Stock Mismatches:** Quantities are not decremented atomically at checkout or cleanly restored on cancellation.
2. **Unverified Bank Transfers:** Customers lack structured **ABA Bank** and **ACLEDA Bank** KHQR checkout with clear `Awaiting Verification` → `Paid` admin review.
3. **Opaque Local Deliveries:** Customers cannot save structured Cambodia addresses, track live courier locations, or confirm parcel receipt securely with a single-use OTP.

---

## 3. Project Objectives

1. Deliver a responsive **Material Design 3** Customer App, Admin Web Dashboard, and Delivery Driver App with Light/Dark themes and English/Khmer support.
2. Guarantee **atomic inventory control** during checkout and valid cancellations using Cloud Firestore transactions.
3. Support **Cash On Delivery (COD)**, **ABA Bank KHQR**, and **ACLEDA Bank KHQR** with USD/KHR conversion and strict manual admin verification.
4. Provide a real-world **Delivery Management System** with Cambodia addresses, configurable delivery zones, 11-step status workflow with audit history, foreground GPS tracking, and backend-verified 6-digit delivery OTPs.
5. Enforce strict **role-based access control** (`customer`, `driver`, `admin`) across Flutter routing, Cloud Firestore rules, and the Node.js Vercel backend.

---

## 4. Main Features

### Customer Application (Android, iOS & Web)
- **Splash, Onboarding & Auth:** Animated splash, 4-slide onboarding, Email/Password Register & Login with **Remember Me**, **Forgot Password**, and **Guest Browsing**.
- **Discovery & Filtering:** Search bar, promotional banner slider, Categories, **Shop by Brand**, New Arrivals, Popular & Featured shoes, plus filters by **Category, Brand, EU Size, Color, Price Range, In-Stock Only**, and Sort (`Featured`, `Price`, `Top Rated`, `Newest`).
- **Product Details:** Swipeable multi-image gallery with **tap-to-zoom**, EU/US/UK/CM **Size Guide**, EU size & color chips, live stock badges, customer reviews, related products, **Add to Cart**, and **Buy Now**.
- **Wishlist & Shopping Cart:** Firestore-synced dedicated **Wishlist Screen**, stock-capped cart quantities, free shipping progress (**\$80+**), 10% VIP discount (**\$150+**), and promo codes (`STEP10`, `FREESHIP`, `SMART20`).
- **Cambodia Addresses & 3-Step Checkout:** Manage Cambodia addresses (Province/City, Khan/District, Sangkat/Commune, Village, Street, House, Khmer text, GPS capture, and interactive `flutter_map` pin picker), configurable delivery zones (**Phnom Penh \$1.50**, **Nearby \$2.50**, **Other Provinces \$3.00**, Free **\$80+**), server-side quote verification (`/api/order-quote`), and **COD / ABA KHQR / ACLEDA KHQR** payment selection.
- **Live Order Tracking & Delivery OTP:** Real-time `flutter_map` showing destination & live driver GPS markers, distance/ETA estimate, stale-location warning, assigned driver card (`Call Driver` shown only during active delivery), customer-only **6-digit Delivery OTP** generator, 11-step progress timeline, audit history, **Cancel Pending Order**, **Buy Again**, and **Report a Problem**.
- **Profile & Preferences:** Cloudinary profile avatar upload/replace/remove, Delivery Addresses manager, Wishlist, Order History, **English / ខ្មែរ** language switcher, **Dark Mode**, and **Help & Support**.

### Delivery Driver Application (`/#/driver`)
- **Role-Protected Access:** Only users promoted to `role: "driver"` by an Administrator can access `/driver`; drivers can read only their assigned orders.
- **Driver Dashboard:** **Online / Offline** switch, foreground GPS sharing indicator, 5 KPI cards (Today's Deliveries, Assigned, Active, Completed, COD Collected), and assigned orders list.
- **Driver Order Detail:** Customer info, address & map, **Call Customer** (`tel:`), **Open Navigation** (Google Maps), clear **COD Amount to Collect** vs **Already Paid** alert, **Accept & Confirm Pickup**, **Start Delivery**, **Confirm Delivery (6-Digit Customer OTP + COD Confirmation)**, and **Report Failed Delivery**.

### Admin Web Dashboard (`/#/admin-login`)
10-section responsive portal strictly guarded by `users/{uid}.role == 'admin'`:
1. **Dashboard:** KPI cards, 6-month `fl_chart` Sales & Monthly Orders charts, pending bank payment alerts, and low-stock quick restock.
2. **Products:** Full CRUD, multiple Cloudinary signed image uploads (JPG/JPEG/PNG/WebP ≤ 5 MB) with previews, progress bars, replace/remove, orphan rollback, and external URL compatibility.
3. **Categories:** CRUD with Cloudinary image uploads and live product counts.
4. **Orders:** Search/filter across all 11 delivery statuses, status transitions, and payment verification.
5. **Inventory:** Active SKU/unit KPIs, Low-Stock/Out-of-Stock filters, `+5` / `+10` quick restock, and exact stock editor.
6. **Payments:** Reference search, pending ABA/ACLEDA verification queue (`Verify & Mark Paid`), refund tracking, and COD reconciliation.
7. **Deliveries:** 6 delivery KPIs, assign/reassign drivers (blocks unpaid KHQR dispatch), reschedule failed deliveries, view map & audit logs, manage driver profiles & roles, **Settle COD**, and edit **Delivery Zones**.
8. **Customers:** Searchable customer directory with order counts.
9. **Reports:** Today / 7-Day / 30-Day / All-Time real Firestore revenue, top-selling products, payment breakdown, and delivery rates.
10. **Settings:** Live ABA & ACLEDA merchant account editor, Dark Mode, English/Khmer language toggle, secure password rotation, and sample catalog seeder.

---

## 5. Technologies Used

| Layer | Technology |
| :--- | :--- |
| **Framework & UI** | Flutter 3.x (`3.50.1`), Dart (`3.14.0`), Material Design 3 |
| **State & Routing** | `provider` (`Auth`, `Product`, `Category`, `Cart`, `Order`, `Delivery`, `Theme`, `Locale`), `go_router` |
| **Database & Hosting** | Firebase Authentication, Cloud Firestore (Spark Free), Firebase Hosting |
| **Trusted Backend** | Node.js serverless API on **Vercel Hobby Free** (`cloudinary_signer/`) with Firebase Admin SDK & per-IP rate limiting |
| **Media Storage** | **Cloudinary Free** (`bgfxrpxs`) via authenticated SHA-1 signed uploads & deletes |
| **Maps, GPS & QR** | `flutter_map`, `latlong2` (OpenStreetMap raster tiles), `geolocator`, `url_launcher`, `qr_flutter`, `fl_chart` |

---

## 6. System Architecture

![System Architecture Diagram](docs/diagrams/01_system_architecture.png)

All 13 editable system, UML, ERD, Sequence, Activity, State, and DFD diagrams (`.drawio`, `.svg`, `.png`, `.mmd`) are in [docs/diagrams/](docs/diagrams/).

---

## 7. Folder Structure

```text
smart_shoe_store/
├── assets/images/app_logo.png     # Official brand logo asset
├── config/cloudinary.public.json  # Public (non-secret) Cloudinary Cloud Name & Vercel backend URL
├── lib/
│   ├── main.dart                  # Firebase initialization & MultiProvider root
│   ├── app.dart                   # MaterialApp.router with Light/Dark themeMode
│   ├── config/                    # Material 3 themes & CloudinaryConfig
│   ├── core/                      # AppColors, AppConstants, DeliveryConstants, PaymentMethods, AppException
│   ├── localization/              # English & Khmer AppStrings dictionary
│   ├── models/                    # AppUser, ShoeCategory, ShoeProduct, CartItem, StoreOrder, DeliveryAddress, DeliveryZone, DriverProfile, DeliveryRecord
│   ├── providers/                 # Auth, Category, Product, Cart, Order, Delivery, Theme, Locale providers
│   ├── routes/app_router.dart     # Customer, Driver & Admin role-guarded GoRouter
│   ├── services/                  # AuthService, FirestoreService, StorageService, DeliveryService, LocationService, SeedService
│   ├── screens/                   # Splash, Onboarding, Auth & Customer screens (Home, Listing, Detail, Wishlist, Cart, Checkout, Addresses, Orders, Live Tracking, Profile)
│   ├── driver/                    # DriverDashboardScreen & DriverOrderDetailScreen
│   ├── admin/                     # Admin Shell, Dashboard, Products, Categories, Orders, Inventory, Payments, Deliveries, Customers, Reports, Settings
│   ├── widgets/                   # AppLogo, ProductCard, BannerSlider, BankPaymentDialog, StatusBadge, ThemeToggleButton
│   └── utils/                     # Formatters, Validators, SampleData
├── cloudinary_signer/             # Vercel Hobby Node.js backend (/api/health, /api/cloudinary-sign, /api/cloudinary-delete, /api/delivery-otp, /api/order-quote)
├── test/widget_test.dart          # 44 automated Flutter unit & widget tests
├── docs/                          # Final Report, 20-Slide Presentation, EN/KH Script, 13 Diagrams, Defense Q&A, Manuals, Screenshots
├── firestore.rules                # Hardened Customer/Driver/Admin Firestore RBAC rules
├── firestore.indexes.json         # Composite indexes for driver orders & live deliveries
└── pubspec.yaml
```

---

## 8. Installation & Setup

### Prerequisites
- Flutter 3.x & Dart 3.x (`flutter doctor -v`)
- Android Studio (with JDK 21+ for release builds) and/or Xcode (macOS)
- Node.js 18+, Firebase CLI (`firebase-tools`), and Vercel CLI (`vercel`)

### 1. Clone & Install Dependencies
```bash
git clone https://github.com/vidtsugikuni/Smart-Shoes-Store.git
cd Smart-Shoes-Store
flutter pub get
cd cloudinary_signer && npm install && cd ..
```

### 2. Firebase Setup (Spark Free Plan)
```bash
firebase login
flutterfire configure --project=smart-shoe-store-92523 --platforms=android,ios,web
firebase deploy --only firestore:rules,firestore:indexes --project smart-shoe-store-92523
```
*(Note: `lib/firebase_options.dart` is excluded via `.gitignore` and never committed.)*

### 3. Vercel Backend & Cloudinary Setup (Free Tiers — Zero Secrets in Flutter)
Configure these 4 **Production** environment variables in Vercel (`m3-shoes-signer`):
- `CLOUDINARY_CLOUD_NAME`
- `CLOUDINARY_API_KEY`
- `CLOUDINARY_API_SECRET`
- `FIREBASE_SERVICE_ACCOUNT_JSON` (Firebase Console → Project Settings → Service Accounts → Generate new private key)

Then deploy the backend:
```bash
cd cloudinary_signer
vercel --prod
curl -s https://m3-shoes-signer.vercel.app/api/health
```
**Delivery map tiles:** The default is the OpenStreetMap standard HTTPS endpoint for low-volume interactive use. Flutter's native tile cache is enabled by `flutter_map` 8.2.2; web relies on browser HTTP caching. Respect the [OSM tile usage policy](https://operations.osmfoundation.org/policies/tiles/), show attribution, and do not bulk download or prefetch. For commercial growth or service-level guarantees, use a contracted tile provider and compile with its public URL and matching attribution using `--dart-define=MAP_TILE_URL=...`, `--dart-define=MAP_TILE_ATTRIBUTION=...`, and `--dart-define=MAP_TILE_ATTRIBUTION_URL=...`. Never embed unrestricted private credentials in Flutter builds.

Public client config lives in `config/cloudinary.public.json` (contains only the public Cloud Name and backend HTTPS URL — never API secrets). `lib/config/cloudinary_config.dart` uses the same public project defaults so a normal `flutter run -d chrome` or IDE Run/Debug works without extra flags. Keep the two values in sync; explicit `--dart-define` or `--dart-define-from-file` values still override the defaults. After changing any compile-time configuration, stop and restart Flutter (hot reload is not sufficient). API secrets and the Firebase Admin service account must remain on Vercel only.

---

## 9. Database Structure (Cloud Firestore)

| Path | Purpose | Access Rule |
| :--- | :--- | :--- |
| `users/{uid}` | Customer, Driver & Admin profiles | Owner or Admin read; self-signup forced to `role: "customer"`; only Admin can assign `driver`/`admin`. |
| `users/{uid}/addresses/{id}` | Saved Cambodia/Khmer delivery addresses | Strictly private to owning customer or Admin. |
| `categories/{id}` | Shoe categories | Public read; Admin write. |
| `products/{id}` | Catalog, stock, reviews & `imagePublicIds` | Active public read; Admin CRUD; bounded atomic stock updates at checkout/cancellation. |
| `cart/{uid}/items/{key}` | Synced customer shopping cart | Owner or Admin only. |
| `orders/{id}` | Orders, KHQR refs, delivery fields & `statusHistory` | Owner, Admin, or **assigned Driver only**; strict forward transitions; drivers cannot mark `Delivered` directly. |
| `drivers/{driverId}` | Driver fleet, availability, COD balances & last GPS | **Admin and owning Driver only** (customers never read `drivers/{id}`). |
| `deliveries/{orderId}` | Live tracking doc (purges GPS on completion/cancel) | Owner, Admin, or assigned Driver only; GPS writes allowed only during `Picked Up` / `Out for Delivery`. |
| `delivery_zones/{zoneId}` | Configurable Cambodia delivery zone fees | Public read; Admin write. |
| `delivery_otps/{orderId}` | Salted SHA-256 6-digit OTP verification records | `allow read, write: if false;` (Firebase Admin SDK backend only). |
| `settings/payments` | Store ABA & ACLEDA KHQR merchant details | Public read; Admin write. |

---

## 10. Running Customer, Driver & Admin Apps

- **Web (Customer, Admin & Driver):**
  ```bash
  flutter run -d chrome --dart-define-from-file=config/cloudinary.public.json
  ```
- **Android / iOS Device:**
  ```bash
  flutter run --dart-define-from-file=config/cloudinary.public.json
  ```
- **Live URLs:**
  - Customer Storefront: https://smart-shoe-store-92523.web.app
  - Admin Web Dashboard: https://smart-shoe-store-92523.web.app/#/admin-login
  - Driver Dashboard: https://smart-shoe-store-92523.web.app/#/driver
  - Signing & Delivery Backend: https://m3-shoes-signer.vercel.app/api/health

---

## 11. Testing & Verification Commands

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
cd cloudinary_signer && npm test
```

Latest automated verification: **118 / 118 passing tests** (`44` Flutter unit & widget tests, `17` Node.js backend security/OTP/rate-limit tests, `46` Firebase Emulator Auth/Firestore/Storage RBAC tests, and `11` 3-account end-to-end delivery workflow tests) with **0 analyzer issues**.

---

## 12. Screenshots

| Customer Login | Customer Home (Mobile) | Categories | Dark Mode |
| :---: | :---: | :---: | :---: |
| ![Login](docs/screenshots/01_login_screen.png) | ![Home](docs/screenshots/04_customer_home_mobile.png) | ![Categories](docs/screenshots/06_categories_screen.png) | ![Dark Mode](docs/screenshots/12_customer_home_dark_mode.png) |

| Responsive Desktop Storefront | Admin Web Login |
| :---: | :---: |
| ![Desktop Home](docs/screenshots/05_customer_home_desktop.png) | ![Admin Login](docs/screenshots/10_admin_login_web.png) |

---

## 13. Known Limitations

- **Bank Payment Verification:** ABA Bank and ACLEDA Bank KHQR transfers use manual administrator verification (`Awaiting Verification` → `Paid`) because automated real-time bank webhooks require commercial Bakong/merchant API contracts.
- **Foreground GPS Tracking:** Driver live tracking uses foreground ("while using the app") GPS updates throttled to reduce Firestore writes and automatically stops/purges coordinates upon delivery or cancellation.
- **Firebase Admin SDK Key on Vercel:** Live production signed Cloudinary uploads, `/api/delivery-otp`, and `/api/order-quote` require setting `FIREBASE_SERVICE_ACCOUNT_JSON` in Vercel Production.

---

## 14. Author Information

- **Student Name:** NGY David
- **Major:** Information Technology Engineering
- **Project:** M3 Shoes Store — Mobile-Based Shoe Ordering, Inventory, and Delivery Management System
- **GitHub:** https://github.com/vidtsugikuni

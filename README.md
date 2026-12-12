<<<<<<< HEAD
# Smart-Shoes-Store
=======
# SMART SHOE STORE — Step in Style

A full-stack **Flutter 3.x + Firebase** e-commerce shoe shopping mobile application and **Flutter Web Admin Dashboard** built with Clean Architecture, Provider state management, and Material Design 3.

---

## Brand Palette
- **Primary Color**: `#6C3EF4` (Purple)
- **Secondary Color**: `#8E5CFF`
- **Background**: `#F8F6FF`

---

## Features

### Customer Mobile Application
1. **Splash Screen**: Animated shoe logo, app title, and *Step in Style* tagline.
2. **Onboarding Screens**: 4 interactive slides (Welcome, Latest Sneakers Collection, Easy Online Ordering, Fast Delivery Service).
3. **Firebase Authentication**:
   - **Register**: Full Name, Email, Phone Number, Password, Confirm Password.
   - **Login**: Email, Password, Remember Me, Forgot Password.
4. **Home Screen**: Search bar, auto-playing promotional Banner Slider, Categories strip, New Arrival Shoes, Popular Products, and Featured Products.
5. **Categories Screen**: Sneakers, Running, Basketball, Sports, and Casual cards with icons and live product counts.
6. **Product Listing Screen**: Live search, category filter chips, price range slider & sort filter sheet, responsive grid view with ratings & favorite toggle.
7. **Product Detail Screen**: Multi-image gallery with thumbnail strip, brand, description, EU size selection, color selection, stock availability, customer reviews (read & submit), **Add to Cart**, and **Buy Now**.
8. **Shopping Cart**: Quantity stepper, item removal, Cart Total, Discount (10% over \$150), Delivery Fee (free over \$80), Grand Total, and Firestore cart sync.
9. **Checkout Screen**: Full Name, Phone Number, Delivery Address, Cash On Delivery payment method, Order Summary, Total Price, and **Place Order**.
10. **Order Success Screen**: Animated confirmation badge, generated Order Number, and **Continue Shopping** button.
11. **My Orders Screen**: Filterable order history with status badges (`Pending`, `Processing`, `Shipping`, `Delivered`, `Cancelled`) and expandable item breakdowns.
12. **Profile Screen**: User info & profile editor, Saved Favorites sheet, Order History shortcut, demo catalog loader, and Logout.

### Admin Web Dashboard
1. **Admin Login**: Email & password login enforcing `role == 'admin'` from Firestore.
2. **Dashboard Analytics**:
   - KPI cards: Total Customers, Total Products, Total Orders, Total Revenue.
   - `fl_chart` **Sales Analytics** line chart & **Monthly Orders** bar chart.
   - Recent orders list.
3. **Product Management**: Add, edit, delete shoes with multiple image uploads to **Firebase Storage** (plus URL support), sizes, colors, stock, and New Arrival / Popular / Featured flags.
4. **Category Management**: Full CRUD for Sneakers, Running, Basketball, Casual, Sports, and custom categories.
5. **Order Management**: Search & status filter, full customer/shipping info, and status updater (`Pending`, `Processing`, `Shipping`, `Delivered`, `Cancelled`).
6. **Customer Management**: Customer Name, Email, Phone, and Total Orders count.
7. **Settings**: One-click **Seed Sample Store Data** tool to populate Cloud Firestore.

---

## Project Structure

```text
lib/
├── core/
│   ├── constants/        # Brand colors & global store constants
│   ├── errors/           # AppException & FirebaseAuth error mapping
│   └── widgets/          # GradientButton, EmptyState, SectionHeader
├── config/
│   └── theme.dart        # Material Design 3 theme configuration
├── models/               # AppUser, ShoeCategory, ShoeProduct, CartItem, StoreOrder
├── services/             # AuthService, FirestoreService, StorageService, SeedService
├── providers/            # AuthProvider, ProductProvider, CartProvider, OrderProvider, CategoryProvider
├── routes/
│   └── app_router.dart   # Role-aware GoRouter configuration
├── screens/
│   ├── splash/
│   ├── onboarding/
│   ├── auth/
│   └── customer/
├── widgets/              # ProductCard, BannerSlider, ShoeImage, StatusBadge
├── admin/                # Flutter Web Admin Dashboard screens & sidebar shell
├── utils/                # Formatters, Validators, SampleData
├── app.dart
├── firebase_options.dart
└── main.dart
```

---

## Firebase Database Structure

- `users/{uid}`: `name`, `email`, `phone`, `role` (`customer` | `admin`), `address`, `favoriteIds[]`, `totalOrders`, `createdAt`
- `categories/{categoryId}`: `name`, `icon`, `description`, `sortOrder`, `active`
- `products/{productId}`: `name`, `description`, `brand`, `categoryId`, `price`, `originalPrice`, `images[]`, `sizes[]`, `colors[]`, `stock`, `rating`, `reviewCount`, `reviews[]`, `isNewArrival`, `isPopular`, `featured`, `active`, `createdAt`, `updatedAt`
- `cart/{uid}/items/{itemKey}`: `productId`, `productName`, `brand`, `image`, `price`, `size`, `color`, `quantity`, `updatedAt`
- `orders/{orderId}`: `userId`, `customerName`, `phone`, `address`, `items[]`, `subtotal`, `deliveryFee`, `discount`, `total`, `status`, `paymentMethod`, `createdAt`

---

## Installation & Setup Guide

### 1. Prerequisites
- Flutter 3.x & Dart 3.x installed (`flutter doctor`)
- A Firebase project with **Authentication (Email/Password)**, **Cloud Firestore**, and **Firebase Storage** enabled
- Firebase CLI (`npm install -g firebase-tools`) & FlutterFire CLI (`dart pub global activate flutterfire_cli`)

### 2. Configure Firebase
This project includes `lib/firebase_options.dart` and native config files. To point to your own Firebase project:
```bash
firebase login
flutterfire configure
```
Select **Android**, **iOS**, and **Web**.

### 3. Deploy Security Rules
```bash
firebase deploy --only firestore:rules,storage
```

### 4. Install Dependencies & Run
```bash
flutter pub get
```

Run Customer Mobile App (Android/iOS):
```bash
flutter run
```

Run Admin Web Dashboard (Chrome):
```bash
flutter run -d chrome
```
(Web opens directly on `/admin-login`; mobile opens on `/splash`.)

Build Production Web Bundle:
```bash
flutter build web --release
```

### 5. Create an Admin Account & Seed Sample Data
1. Register a regular user account in the Customer App.
2. Open **Firebase Console → Firestore → `users/{uid}`** and change `role` from `"customer"` to `"admin"`.
3. Sign in at `/admin-login` on Flutter Web.
4. Go to **Settings → Seed Sample Store Data** to populate the 5 shoe categories and 10 sample products into Firestore.

---

## Verification & Testing
```bash
flutter analyze
flutter test
```
>>>>>>> c1200eb (Initial commit for smart_shoe_store)

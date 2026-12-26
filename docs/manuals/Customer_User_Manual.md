# M3 Shoes Store — Customer User Manual

**Author:** NGY David (Information Technology Engineering)  
**Live App:** https://smart-shoe-store-92523.web.app

---

## 1. Getting Started
1. **Mobile App (Android/iOS):** Launch **M3 Shoes Store** to view the animated Splash Screen and 4-slide Onboarding guide. Tap **Get Started** or **Skip** to open the Login screen.
2. **Customer Web App:** Open https://smart-shoe-store-92523.web.app in any modern browser.
3. **Guest Browsing:** Tap **Browse Store as Guest** on the Login screen to explore shoes, categories, brands, and product details before creating an account.

## 2. Creating an Account & Signing In
- **Register:** Tap **Register** on the Login screen, fill in **Full Name**, **Email**, **Phone Number**, **Password** (minimum 6 characters), and **Confirm Password**, then tap **Create Account**.
- **Login:** Enter your email and password, optionally toggle **Remember me**, and tap **Login**.
- **Forgot Password:** Tap **Forgot Password?**, confirm your email address, and click **Send Link** to receive a Firebase Authentication reset link.

## 3. Browsing, Searching & Filtering Shoes
- **Home Screen:** Browse featured banners, tap any **Category** card (`Sneakers`, `Running`, `Basketball`, `Sports`, `Casual`), or tap a **Shop by Brand** chip (`Nike`, `Adidas`, `Jordan`, `Puma`, `New Balance`, `Reebok`, `Under Armour`, `Vans`).
- **Search & Filter:** Tap the search bar to open **Product Listing**. Filter by keyword, Category chips, Brand chips, or tap the purple filter button to set a **Price Range** slider and **Sort By** option (`Featured`, `Price: Low to High`, `Price: High to Low`, `Top Rated`, `Newest`).
- **Dark Mode:** Tap the moon/sun icon in the top-right corner of Home or Login, or switch **Dark Mode** in the **Profile** tab.

## 4. Product Details, Reviews & Wishlist
1. Tap any product card to view its multi-image gallery. Tap the main photo to open **pinch-to-zoom** fullscreen preview.
2. Select your **EU Size**, **Color**, and **Quantity** (automatically capped at available stock).
3. Tap the heart icon in the top-right corner to save or remove the shoe from your **Saved Favorites**.
4. Scroll down to read **Customer Reviews**, submit your own star rating via **Write Review** (requires sign-in), or browse **You Might Also Like** recommendations.
5. Tap **Add to Cart** to keep shopping, or **Buy Now** to go directly to Checkout for that item without affecting your saved cart.

## 5. Shopping Cart & Rewards
- Open the **Cart** tab to adjust item quantities (`+` / `-`), remove items, or clear the cart.
- Track your live reward progress bar at the bottom of the cart:
  - **\$80+ subtotal:** Unlocks **FREE Delivery** (otherwise \$5.00 standard fee).
  - **\$150+ subtotal:** Unlocks an automatic **10% VIP Discount**.
- Signed-in customers have their cart synchronized automatically to Cloud Firestore.

## 6. Checkout, Promo Codes & Payment (COD / ABA / ACLEDA)
1. Tap **Proceed to Checkout** (if browsing as a guest, you will be prompted to sign in before placing an order).
2. Confirm your **Full Name**, **Phone Number**, and **Delivery Address**.
3. *(Optional)* Enter or tap a **Promo Code** chip:
   - `STEP10` — Extra 10% off subtotal
   - `FREESHIP` — Waives the \$5.00 delivery fee
   - `SMART20` — \$20.00 off orders of \$100 or more
4. Choose a **Payment Method**:
   - **Cash On Delivery (COD):** Pay cash when your shoes arrive. Tap **Place Order**.
   - **ABA Bank (KHQR / ABA Pay)** or **ACLEDA Bank (KHQR / ToanChet):** Tap **Pay with ABA/ACLEDA & Place Order** to open the KHQR payment dialog displaying USD and KHR (`៛`) totals, copyable account number, and KHQR ID. After transferring in your bank app, enter your transfer reference and tap **I Have Completed Payment**. Your order is created with status `Pending` and payment status `Awaiting Verification` until confirmed by the store administrator.

## 7. Tracking Orders, Cancellation & Profile
- Open the **Orders** tab to filter orders by status (`All`, `Pending`, `Processing`, `Shipping`, `Delivered`, `Cancelled`).
- Tap an order card to view the **4-step tracking timeline**, itemized breakdown, payment status badge, and reference number.
- **Cancel Order:** Available for `Pending` orders; confirming cancellation updates the order to `Cancelled` and restores reserved shoe stock automatically.
- **Buy Again:** Re-adds available items from a past order directly into your cart.
- **Profile Tab:** Edit your name/phone/default address, open **Saved Favorites**, toggle **Dark Mode**, or tap **Logout**.

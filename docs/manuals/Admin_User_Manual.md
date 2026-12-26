# M3 Shoes Store — Administrator User Manual

**Author:** NGY David (Information Technology Engineering)  
**Admin Web Portal:** https://smart-shoe-store-92523.web.app/#/admin-login

---

## 1. Admin Login & Role Security
1. Open https://smart-shoe-store-92523.web.app/#/admin-login (or click **Admin Web Dashboard Login** from `/login`).
2. Enter an administrator email and password.
3. The application verifies that `users/{uid}.role == "admin"` in Cloud Firestore. Standard customer accounts are automatically signed out with an **Access denied** notice.
4. Click the moon/sun button in the top bar (or toggle **Dark Mode** in **Settings**) to switch themes.

## 2. Dashboard Analytics & Alerts
- **KPI Cards:** Monitor live counts for **Total Customers**, **Total Products**, **Total Orders** (with pending count), and **Total Revenue** (excluding cancelled orders).
- **Pending Bank Payments Banner:** Appears whenever ABA or ACLEDA orders have `paymentStatus == "Awaiting Verification"`. Click **Review Payments** to jump directly to the Orders screen.
- **Charts:** View the 6-month **Sales Analytics** revenue trend line and **Monthly Orders** bar chart.
- **Low Stock Inventory Alerts:** Lists active shoes at or below 15 pairs in stock. Click **+10 Stock** next to any item to immediately restock it in Cloud Firestore.

## 3. Product Management & Firebase Storage Images
1. Select **Products** in the left sidebar and click **Add Product** (or click the edit icon on an existing product).
2. Fill in **Product Name**, **Brand**, **Category**, **Price (\$)**, **Stock Quantity**, and **Description**.
3. **Images:**
   - Click **Pick Images** to select one or more **JPG, JPEG, PNG, or WebP** files (maximum **5 MB** per image). Validated thumbnails appear immediately; click **Replace** or the red **×** button on any thumbnail to update or remove photos.
   - Or paste an external `https://` image URL and click **Add**.
   - Click **Save Product** to upload selected images to `products/{productId}/{imageId}` in Firebase Storage with a live progress bar, save URLs to Firestore, and clean up any removed Storage files.
4. Toggle **Available Sizes**, **Available Colors**, and storefront badges (**New Arrival**, **Popular Product**, **Featured Product**).
5. Deleting a product sets `active: false` so historical orders remain intact while removing the item from the public storefront.

## 4. Category Management
- Select **Categories** to create, edit, reorder (`sortOrder`), hide (`active: false`), or delete shoe categories (`Sneakers`, `Running`, `Basketball`, `Sports`, `Casual`, or custom categories). Each card displays live product counts.

## 5. Order Fulfillment & Bank Payment Verification
1. Select **Orders** in the sidebar (a numeric badge indicates pending orders).
2. Search by **Order ID**, **Customer Name**, or **Phone**, or filter by status chips.
3. **Verifying ABA / ACLEDA Transfers:**
   - Check the order's **Payment Method**, `Awaiting Verification` badge, and **Ref** number against your real ABA or ACLEDA merchant statement.
   - Once funds are confirmed, change the **Payment** dropdown to **Paid** and advance **Order Status** from `Pending` → `Processing` → `Shipping` → `Delivered`.
4. **Cancelling Orders:** Changing a `Pending` or `Processing` order to `Cancelled` executes an atomic Firestore transaction that restores purchased item quantities back into product stock.

## 6. Customer Management
- Select **Customers** to search registered shoppers by name, email, or phone and inspect their registration date and total store orders.

## 7. Settings, Bank Accounts & Account Security
- **Account Security:** Use **Change Password** (requires re-authentication with current password and a new 8+ character password) or **Send Reset Email** to rotate your admin password securely via Firebase Authentication.
- **Bank Payment Accounts (ABA & ACLEDA):** Update your merchant Account Name, Account Number, and KHQR ID for both ABA Bank and ACLEDA Bank and click **Save Bank Settings** (stored in Firestore `settings/payments` and reflected immediately in Customer Checkout).
- **Sample Store Data:** Click **Seed Sample Store Data** to populate starter categories and 10 sample shoe listings.
- **Sign Out:** Click **Sign Out** (or **Logout** in the sidebar) when finished.

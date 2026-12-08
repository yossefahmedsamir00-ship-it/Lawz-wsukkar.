# Loza & Sokkar

Storefront and admin dashboard for Loza & Sokkar.

## Supabase setup
1. Open the Supabase project with reference: `kndqyctegqypvxzdydcy`.
2. In SQL Editor, open and run `supabase/schema-v2.sql` for a fresh setup. Then apply every SQL file in `supabase/migrations/` in filename order. These migrations have already been applied to the connected live project.
3. Create the owner's Auth account in Supabase Authentication.
4. Set the owner's `app_metadata.role` to `owner` using a trusted admin workflow. Never expose a service-role key in this repository or browser.
5. In the Admin dashboard, configure the Project URL and **publishable key** (or legacy anon key), then sign in.
6. In Supabase Authentication, set the designated store owner's **App Metadata** claim to `{"role":"owner"}`. Do not assign it to an arbitrary account or use `user_metadata` for authorization.
7. In Supabase Authentication → Settings / Password Security, enable **Leaked Password Protection**.
8. Add the real product catalogue, contact links, and approved payment methods before opening the storefront.
9. Owner-only operating expenses are stored in `public.expenses`; confirm that the additive migration has been applied.

Project URL: `https://kndqyctegqypvxzdydcy.supabase.co`

## Firebase Hosting
Firebase Hosting configuration is already present in `firebase.json`.

From a trusted computer with Node.js and Firebase CLI:
```bash
npm install -g firebase-tools
firebase login
firebase init hosting
# Choose the existing Firebase project, set public directory to ., and preserve firebase.json
firebase deploy --only hosting
```

Do not select a build directory: this is a static HTML/JS project. Confirm the Firebase project ID and deployment output before sharing a live Hosting URL.

## One-time Firebase deploy authorization
The live deploy workflow expects a GitHub Actions repository secret named:
`FIREBASE_SERVICE_ACCOUNT_LOZA_AND_SOKAR`

To create it:
1. In Firebase Console, open Project settings → Service accounts → Generate new private key for project `loza-and-sokar`.
2. Open the GitHub repository Settings → Secrets and variables → Actions.
3. Create a repository secret with the exact name above and paste the full JSON key file contents as its value.
4. Do not commit the JSON key, put it in site code, or share it in chat. Anyone with this key may be able to deploy to the Firebase project.
5. The secret value must be the raw contents of the downloaded JSON private-key file, beginning with `{` and containing fields such as `type`, `project_id`, `private_key`, and `client_email`. Do not paste the Firebase Admin SDK JavaScript snippet (for example, `var admin = ...`) or the file path.

After saving the secret, open the repository Actions tab, select “Deploy Loza & Sokkar to Firebase Hosting”, choose the `main` branch, and click “Run workflow”. Future pushes to Hosting files on `main` deploy automatically.

## Functional baseline and remaining owner setup
The app uses plain HTML/CSS/JavaScript with Supabase as the shared database. The storefront reads active products, enabled payment methods, and a public-only `storefront_settings` projection (store name and social/contact links). Private `store_settings` and `expenses` are owner-only; never place financial settings in the public projection. Customers can submit orders and messages through insert-only Data API permissions; the browser requests minimal responses so customer records are never exposed back to anonymous sessions. The storefront loads its product catalogue, enabled payment methods, and public contact links from Supabase on startup. The admin dashboard manages products, stock, orders, payment methods, messages, settings, and owner-only expenses. Order status is forward-only: new → preparing → shipped → delivered. Cancellation is allowed only before shipment and restores reserved stock once. Cancelled and delivered orders are final; shipped orders can only advance to delivered.

Before production use:
- Assign the `owner` App Metadata claim to the correct owner Auth user; this repository does not guess which of the existing Auth users is the store owner.
- Enable Leaked Password Protection in Supabase Auth settings.
- Add actual products, product images, contact links, and approved payment methods.
- Test a customer order and verify the server-calculated total and stock decrement before sharing the storefront.
- Configure and verify Firebase Hosting deployment separately. Branch-only code changes are not a live deployment.

The browser stores the Auth session in localStorage. The client refreshes short-lived access tokens before expiry; never put a secret/service-role key in the browser or repository.


## Current operational blockers (2026-12-08)
- The connected Supabase project currently has two Auth users and **zero** users with `app_metadata.role = owner`. The correct store-owner account must be confirmed before enabling the Owner claim; do not guess or assign it to an arbitrary account.
- Leaked Password Protection is currently disabled in Supabase Auth settings and must be enabled in the Dashboard under Authentication → Settings → Password Security.
- The database currently has no products or orders. Add the client's real catalogue and verify a real test order before launch.
- The storefront contact form and Supabase-backed catalogue/checkout wiring are included in the functional-baseline branch. These changes are not live until merged and deployed.

- The live project now also has a database trigger that restores inventory exactly once when an eligible order is cancelled. Reopening a cancelled order is blocked; a new order must be created instead.


## Payment methods and receipt review
- The Owner can add, edit, enable/disable, delete, and order payment methods from Admin.
- Each method supports a type, beneficiary name, account identifier / wallet number / alias, HTTPS payment link, customer instructions, and optional receipt requirement.
- Storefront checkout displays only enabled methods and their payment instructions. This is manual payment guidance; it is not an integrated payment gateway.
- Customers may upload a JPG, PNG, WEBP, or PDF receipt (maximum 5 MB). Receipts are stored in a private Supabase Storage bucket; only the Owner can create a signed viewing URL.
- Orders default to `payment_status = pending`. The Owner can mark payment confirmed only after verifying the money arrived. Uploading a receipt does not automatically confirm payment.
- The store uses Jordanian dinar (JOD) for displayed prices and order totals.

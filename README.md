# Loza & Sokkar — storefront starter

Arabic RTL accessory storefront, with a client-side cart, sample products, demo checkout, and demo inventory/admin dashboard.

## Current prototype
- Responsive Arabic RTL storefront and product categories
- Cart persisted with localStorage key `loza_cart`
- Demo orders and stock decrement on order submission (local only)
- Stock warning threshold and demo inventory dashboard
- Browser notification permission flow (foreground/local demo only)
- Admin demo passcode: `loza-demo` (not secure; prototype only)

## Important
This is a prototype. Order data and stock are stored only in the browser. No server, payment processing, real push notification service, authentication, or Supabase integration is configured. Do not use this for live customer data yet.

## Roadmap
1. Connect Supabase using Edge Functions/API-v2, with Row Level Security.
2. Secure owner/admin login and role-based authorization.
3. Real product/variant stock ledger and transactional reservation/decrement.
4. Server-backed order workflow and COD checkout.
5. Web Push (service worker + VAPID + server delivery) and notification inbox.
6. QA: accessibility, mobile browsers, edge cases, security, and performance.

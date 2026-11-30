# Loza & Sokkar

Storefront and admin dashboard for Loza & Sokkar.

## Supabase setup
1. Open the Supabase project with reference: `kndqyctegqypvxzdydcy`.
2. In SQL Editor, open and run `supabase/schema-v2.sql`.
3. Create the owner's Auth account in Supabase Authentication.
4. Set the owner's `app_metadata.role` to `owner` using a trusted admin workflow. Never expose a service-role key in this repository or browser.
5. In the Admin dashboard, configure the Project URL and anon/publishable key, then sign in.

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

## Status
Firebase deployment and Supabase schema setup must be completed and tested in their dashboards before calling this site production-ready. Local browser storage remains available when cloud configuration is absent.

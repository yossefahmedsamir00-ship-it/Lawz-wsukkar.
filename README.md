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

## Status
Firebase deployment and Supabase schema setup must be completed and tested in their dashboards before calling this site production-ready. Local browser storage remains available when cloud configuration is absent.

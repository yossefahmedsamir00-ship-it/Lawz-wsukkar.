# Deployment notes

## Firebase Hosting
1. Create/select a Firebase project in your own console.
2. Install Firebase CLI, authenticate, and set your project ID in a local .firebaserc (copy .firebaserc.example).
3. Deploy Hosting with `firebase deploy --only hosting`.
4. Hosting can serve the current prototype. This prototype uses browser localStorage and is not production commerce infrastructure.

## Supabase
- schema.sql is a starting schema only, not applied to a project.
- Both connected Supabase projects reported INACTIVE during preparation. No project was selected or altered.
- Production order creation should use a secure Edge Function and transaction/RPC that validates product availability, snapshots prices, and adjusts inventory atomically.
- Add owner-only auth, RLS policies, and secrets management before enabling admin writes.
- Do not store payment secrets in the client. Payment-provider integrations must use provider-supported server-side APIs and comply with provider rules.

## Payment methods
Admin can create/edit/toggle display payment methods in the prototype; these settings persist only in that browser. Real payment processing is not implemented. COD/manual transfer instructions can be configured, but do not collect card data in this site.

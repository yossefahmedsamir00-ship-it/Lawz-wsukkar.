# Loza & Sokkar: Firebase Hosting + Supabase

## Firebase
1. Create/select a Firebase project in your account.
2. Install Firebase CLI on a computer and authenticate.
3. Run `firebase init hosting` only if needed; this repository includes `firebase.json`.
4. Deploy from the repository root with `firebase deploy --only hosting`.

## Supabase
The schema in `supabase/schema.sql` is a staged baseline, not applied. Choose an ACTIVE project and review it before applying. Owner policies rely on `app_metadata.role=owner`; do not set this using editable user metadata. Never expose a service-role/secret key in storefront code.

## Current limitation
This file is deployment preparation only. No Firebase project credentials or selected/restored Supabase project are included.

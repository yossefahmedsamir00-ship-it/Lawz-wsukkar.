-- Run once in Supabase SQL Editor for the active Loza & Sokkar project.
-- The owner-only write policy remains unchanged; this grants public read access
-- only to the store_settings rows used for public-facing store configuration.

drop policy if exists "public read store settings" on public.store_settings;
create policy "public read store settings"
on public.store_settings
for select
to anon, authenticated
using (true);

grant select on public.store_settings to anon, authenticated;

-- Remove non-RLS-governed table privileges (TRUNCATE, REFERENCES, TRIGGER)
-- from API roles, then restore only the CRUD privileges used by the app.
revoke all privileges on table public.products, public.orders, public.messages,
  public.payment_methods, public.store_settings, public.storefront_settings, public.expenses
  from anon, authenticated, public;

grant select on table public.products, public.payment_methods, public.storefront_settings to anon;
grant insert on table public.orders, public.messages to anon;

grant select, insert, update, delete on table public.products, public.orders,
  public.messages, public.payment_methods, public.store_settings,
  public.storefront_settings, public.expenses to authenticated;

grant usage on schema public to anon, authenticated;

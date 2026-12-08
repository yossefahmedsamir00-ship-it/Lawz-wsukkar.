-- Restore reserved inventory exactly once when an order is cancelled.
create or replace function private.loza_restore_stock_on_order_cancel()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  item jsonb;
  product_id_value uuid;
  quantity_value integer;
begin
  if old.status = 'cancelled' and new.status <> 'cancelled' then
    raise exception 'Cancelled orders cannot be reopened; create a new order instead';
  end if;

  if old.status <> 'cancelled' and new.status = 'cancelled' then
    if old.status in ('shipped', 'delivered') then
      raise exception 'Orders cannot be cancelled after shipment or delivery';
    end if;

    for item in
      select value from jsonb_array_elements(coalesce(old.items, '[]'::jsonb))
    loop
      product_id_value := (item->>'product_id')::uuid;
      quantity_value := coalesce(nullif(item->>'quantity','')::integer,
                                 nullif(item->>'qty','')::integer, 0);
      if quantity_value > 0 then
        update public.products
        set stock = stock + quantity_value, updated_at = now()
        where id = product_id_value;
      end if;
    end loop;
  end if;

  return new;
end;
$$;

revoke all on function private.loza_restore_stock_on_order_cancel() from public, anon, authenticated;
drop trigger if exists loza_restore_stock_on_order_cancel_trigger on public.orders;
create trigger loza_restore_stock_on_order_cancel_trigger
before update of status on public.orders
for each row execute function private.loza_restore_stock_on_order_cancel();

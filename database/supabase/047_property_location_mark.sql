-- A marked copy of the distribution map (arrow / circle on the house) saved on one
-- property. Each property keeps one mark; saving again replaces it. Anyone who can
-- open the property may save or remove its mark, since marking where the house is
-- is part of working the offer. Stored with the property's images under a fixed caption.
create or replace function public.save_property_location_mark(p_property_id uuid, p_image_data text)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare actor_id text := (auth.uid()::text); image_id uuid;
begin
  if actor_id is null or not public.has_permission('properties','view') or not public.can_view_property(p_property_id) then
    raise exception 'العقار ده مش متاح لحسابك';
  end if;
  if p_image_data is null or length(p_image_data) > 2000000 or p_image_data !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$' then
    raise exception 'الصورة لازم تكون JPG أو PNG أو WebP وحجمها أقل من ١٫٥ ميجا';
  end if;
  delete from public.property_images where property_id = p_property_id and caption = 'موقع العقار';
  insert into public.property_images(property_id, storage_path, caption, sort_order)
  values (p_property_id, p_image_data, 'موقع العقار', -1)
  returning id into image_id;
  insert into public.audit_logs(actor_id, action, entity_type, entity_id, after_data)
  values (actor_id, 'create', 'property_location_mark', image_id::text, jsonb_build_object('property_id', p_property_id));
  return image_id;
end;
$$;
revoke all on function public.save_property_location_mark(uuid,text) from public, anon;
grant execute on function public.save_property_location_mark(uuid,text) to authenticated;

create or replace function public.delete_property_location_mark(p_property_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare actor_id text := (auth.uid()::text);
begin
  if actor_id is null or not public.has_permission('properties','view') or not public.can_view_property(p_property_id) then
    raise exception 'العقار ده مش متاح لحسابك';
  end if;
  delete from public.property_images where property_id = p_property_id and caption = 'موقع العقار';
  insert into public.audit_logs(actor_id, action, entity_type, entity_id, before_data)
  values (actor_id, 'delete', 'property_location_mark', p_property_id::text, jsonb_build_object('property_id', p_property_id));
end;
$$;
revoke all on function public.delete_property_location_mark(uuid) from public, anon;
grant execute on function public.delete_property_location_mark(uuid) to authenticated;

-- What the file shows: the latest mark only.
create or replace function public.get_property_location_mark(p_property_id uuid)
returns table(id uuid, image_data text, created_at timestamptz)
language plpgsql stable security definer set search_path=public,pg_temp as $$
begin
  if (auth.uid()::text) is null or not public.can_view_property(p_property_id) then raise exception 'Property is unavailable'; end if;
  return query select i.id, i.storage_path, i.created_at
    from public.property_images i
    where i.property_id = p_property_id and i.caption = 'موقع العقار'
    order by i.created_at desc limit 1;
end;
$$;
revoke all on function public.get_property_location_mark(uuid) from public, anon;
grant execute on function public.get_property_location_mark(uuid) to authenticated;

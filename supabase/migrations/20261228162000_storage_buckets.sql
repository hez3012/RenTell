-- RenTell Phase 5 — private Storage buckets and object policies (D-123).

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('profile-photos', 'profile-photos', false, 2097152, array['image/jpeg', 'image/png', 'image/webp']),
  ('incident-photos', 'incident-photos', false, 2097152, array['image/jpeg', 'image/png', 'image/webp']),
  ('room-condition-photos', 'room-condition-photos', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- ---------------------------------------------------------------------------
-- profile-photos: path {user_id}/...
-- ---------------------------------------------------------------------------
drop policy if exists profile_photos_select_own on storage.objects;
create policy profile_photos_select_own on storage.objects
  for select to authenticated
  using (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists profile_photos_insert_own on storage.objects;
create policy profile_photos_insert_own on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists profile_photos_update_own on storage.objects;
create policy profile_photos_update_own on storage.objects
  for update to authenticated
  using (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists profile_photos_delete_own on storage.objects;
create policy profile_photos_delete_own on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'profile-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ---------------------------------------------------------------------------
-- incident-photos: path {group_id}/{incident_id}/...
-- View follows incident/groups visibility (with former-member cutoff);
-- uploads are limited to the Owner and active members of the group.
-- ---------------------------------------------------------------------------
drop policy if exists incident_photos_select_visible on storage.objects;
create policy incident_photos_select_visible on storage.objects
  for select to authenticated
  using (
    bucket_id = 'incident-photos'
    and exists (
      select 1
      from public.incident_reports ir
      where ir.occupancy_group_id::text = split_part(name, '/', 1)
        and ir.id::text = split_part(name, '/', 2)
        and public.can_view_incident(ir.id)
    )
  );

drop policy if exists incident_photos_insert_uploader on storage.objects;
create policy incident_photos_insert_uploader on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'incident-photos'
    and exists (
      select 1
      from public.incident_reports ir
      where ir.occupancy_group_id::text = split_part(name, '/', 1)
        and ir.id::text = split_part(name, '/', 2)
        and public.can_upload_group_photo(ir.occupancy_group_id)
    )
  );

drop policy if exists incident_photos_update_uploader on storage.objects;
create policy incident_photos_update_uploader on storage.objects
  for update to authenticated
  using (
    bucket_id = 'incident-photos'
    and exists (
      select 1
      from public.incident_reports ir
      where ir.occupancy_group_id::text = split_part(name, '/', 1)
        and ir.id::text = split_part(name, '/', 2)
        and public.can_upload_group_photo(ir.occupancy_group_id)
    )
  )
  with check (
    bucket_id = 'incident-photos'
    and exists (
      select 1
      from public.incident_reports ir
      where ir.occupancy_group_id::text = split_part(name, '/', 1)
        and ir.id::text = split_part(name, '/', 2)
        and public.can_upload_group_photo(ir.occupancy_group_id)
    )
  );

drop policy if exists incident_photos_delete_uploader on storage.objects;
create policy incident_photos_delete_uploader on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'incident-photos'
    and exists (
      select 1
      from public.incident_reports ir
      where ir.occupancy_group_id::text = split_part(name, '/', 1)
        and ir.id::text = split_part(name, '/', 2)
        and public.can_upload_group_photo(ir.occupancy_group_id)
    )
  );

-- ---------------------------------------------------------------------------
-- room-condition-photos: path {group_id}/{record_id}/...
-- View follows record visibility; only the owning Owner uploads/edits/deletes.
-- ---------------------------------------------------------------------------
drop policy if exists room_condition_photos_select_visible on storage.objects;
create policy room_condition_photos_select_visible on storage.objects
  for select to authenticated
  using (
    bucket_id = 'room-condition-photos'
    and exists (
      select 1
      from public.room_condition_records r
      where r.occupancy_group_id::text = split_part(name, '/', 1)
        and r.id::text = split_part(name, '/', 2)
        and public.can_view_room_condition_record(r.id)
    )
  );

drop policy if exists room_condition_photos_insert_owner on storage.objects;
create policy room_condition_photos_insert_owner on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'room-condition-photos'
    and exists (
      select 1
      from public.room_condition_records r
      where r.occupancy_group_id::text = split_part(name, '/', 1)
        and r.id::text = split_part(name, '/', 2)
        and public.owns_group(r.occupancy_group_id)
    )
  );

drop policy if exists room_condition_photos_update_owner on storage.objects;
create policy room_condition_photos_update_owner on storage.objects
  for update to authenticated
  using (
    bucket_id = 'room-condition-photos'
    and exists (
      select 1
      from public.room_condition_records r
      where r.occupancy_group_id::text = split_part(name, '/', 1)
        and r.id::text = split_part(name, '/', 2)
        and public.owns_group(r.occupancy_group_id)
    )
  )
  with check (
    bucket_id = 'room-condition-photos'
    and exists (
      select 1
      from public.room_condition_records r
      where r.occupancy_group_id::text = split_part(name, '/', 1)
        and r.id::text = split_part(name, '/', 2)
        and public.owns_group(r.occupancy_group_id)
    )
  );

drop policy if exists room_condition_photos_delete_owner on storage.objects;
create policy room_condition_photos_delete_owner on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'room-condition-photos'
    and exists (
      select 1
      from public.room_condition_records r
      where r.occupancy_group_id::text = split_part(name, '/', 1)
        and r.id::text = split_part(name, '/', 2)
        and public.owns_group(r.occupancy_group_id)
    )
  );

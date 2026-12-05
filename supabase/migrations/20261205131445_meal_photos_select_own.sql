-- Storage API dosya silerken önce satırı okur; kendi klasörünü okuma izni
-- olmadan remove() sessizce hiçbir şey silmiyordu. Herkese açık okuma
-- (public URL) bucket ayarından gelir, bu kural sadece API içindir.
create policy "meal-photos: kendi fotoğraflarını listeler" on storage.objects
  for select to authenticated
  using (bucket_id = 'meal-photos'
         and (storage.foldername(name))[1] = (select auth.uid())::text);

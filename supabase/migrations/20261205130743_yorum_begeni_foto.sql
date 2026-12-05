-- Kampüs Sofra: öğün başına yorum, beğeni, isteğe bağlı fotoğraf.
-- Öğün anahtarı: (source, meal_date, meal). source = üniversite id'si ya da 'kyk'.

-- Takma adlar ------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nickname text not null check (char_length(btrim(nickname)) between 2 and 24),
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to anon, authenticated;
grant insert (id, nickname), update (nickname) on public.profiles to authenticated;

create policy "profiles: herkes okur" on public.profiles
  for select to anon, authenticated using (true);
create policy "profiles: kendi profilini ekler" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);
create policy "profiles: kendi profilini günceller" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- Yorumlar -----------------------------------------------------------------
create table public.comments (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  source text not null check (source ~ '^[a-z]{2,16}$'),
  meal_date date not null,
  meal text not null check (meal in ('breakfast', 'lunch', 'dinner')),
  body text check (body is null or char_length(btrim(body)) between 1 and 500),
  photo_path text check (photo_path is null or photo_path ~ '^[0-9a-f-]{36}/[A-Za-z0-9_.-]{1,80}$'),
  report_count int not null default 0,
  hidden boolean not null default false,
  created_at timestamptz not null default now(),
  constraint comments_body_or_photo check (body is not null or photo_path is not null)
);
create index comments_meal_idx on public.comments (source, meal_date, meal, created_at desc);
create index comments_user_idx on public.comments (user_id, created_at desc);
alter table public.comments enable row level security;
revoke all on public.comments from anon, authenticated;
grant select on public.comments to anon, authenticated;
-- hidden / report_count istemciden yazılamaz: sadece bu sütunlara insert izni.
grant insert (source, meal_date, meal, body, photo_path) on public.comments to authenticated;
grant delete on public.comments to authenticated;

create policy "comments: gizli olmayanları herkes okur" on public.comments
  for select to anon, authenticated
  using (not hidden or user_id = (select auth.uid()));
create policy "comments: kendi adına yazar" on public.comments
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (photo_path is null or split_part(photo_path, '/', 1) = (select auth.uid())::text)
  );
create policy "comments: kendi yorumunu siler" on public.comments
  for delete to authenticated using (user_id = (select auth.uid()));

-- Tarih aralığı ve spam sınırı (10 dakikada en fazla 5 yorum).
create function public.comments_before_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.meal_date not between current_date - 60 and current_date + 40 then
    raise exception 'Bu tarihteki öğüne yorum yapılamaz.';
  end if;
  if (select count(*) from public.comments c
      where c.user_id = new.user_id
        and c.created_at > now() - interval '10 minutes') >= 5 then
    raise exception 'Çok hızlı yorum yapıyorsun, birkaç dakika sonra tekrar dene.';
  end if;
  return new;
end;
$$;
revoke execute on function public.comments_before_insert() from public, anon, authenticated;
create trigger comments_before_insert before insert on public.comments
  for each row execute function public.comments_before_insert();

-- Beğeniler ----------------------------------------------------------------
create table public.meal_likes (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  source text not null check (source ~ '^[a-z]{2,16}$'),
  meal_date date not null,
  meal text not null check (meal in ('breakfast', 'lunch', 'dinner')),
  created_at timestamptz not null default now(),
  primary key (source, meal_date, meal, user_id)
);
create index meal_likes_user_idx on public.meal_likes (user_id);
alter table public.meal_likes enable row level security;
revoke all on public.meal_likes from anon, authenticated;
grant select, delete on public.meal_likes to authenticated;
grant insert (source, meal_date, meal) on public.meal_likes to authenticated;

create policy "meal_likes: kendi beğenilerini görür" on public.meal_likes
  for select to authenticated using (user_id = (select auth.uid()));
create policy "meal_likes: kendi adına beğenir" on public.meal_likes
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "meal_likes: kendi beğenisini geri alır" on public.meal_likes
  for delete to authenticated using (user_id = (select auth.uid()));

-- Şikayetler: 3 farklı kişi şikayet edince yorum gizlenir --------------------
create table public.comment_reports (
  comment_id bigint not null references public.comments (id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);
create index comment_reports_user_idx on public.comment_reports (user_id);
alter table public.comment_reports enable row level security;
revoke all on public.comment_reports from anon, authenticated;
grant insert (comment_id) on public.comment_reports to authenticated;

create policy "comment_reports: kendi adına şikayet eder" on public.comment_reports
  for insert to authenticated with check (user_id = (select auth.uid()));

create function public.comment_reports_after_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.comments
     set report_count = report_count + 1,
         hidden = hidden or report_count + 1 >= 3
   where id = new.comment_id;
  return new;
end;
$$;
create function public.comment_reports_before_insert()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.comments c
             where c.id = new.comment_id and c.user_id = new.user_id) then
    raise exception 'Kendi yorumunu şikayet edemezsin.';
  end if;
  return new;
end;
$$;
revoke execute on function public.comment_reports_after_insert() from public, anon, authenticated;
revoke execute on function public.comment_reports_before_insert() from public, anon, authenticated;
create trigger comment_reports_before_insert before insert on public.comment_reports
  for each row execute function public.comment_reports_before_insert();
create trigger comment_reports_after_insert after insert on public.comment_reports
  for each row execute function public.comment_reports_after_insert();

-- Kart altı özeti: beğeni sayısı, ben beğendim mi, yorum sayısı (tek istek) -
create function public.meal_summary(p_source text, p_meal_date date, p_meal text)
returns table (like_count bigint, liked_by_me boolean, comment_count bigint)
language sql stable security definer set search_path = '' as $$
  select
    (select count(*) from public.meal_likes l
      where l.source = p_source and l.meal_date = p_meal_date and l.meal = p_meal),
    exists (select 1 from public.meal_likes l
      where l.source = p_source and l.meal_date = p_meal_date and l.meal = p_meal
        and l.user_id = (select auth.uid())),
    (select count(*) from public.comments c
      where c.source = p_source and c.meal_date = p_meal_date and c.meal = p_meal
        and not c.hidden);
$$;
revoke execute on function public.meal_summary(text, date, text) from public;
grant execute on function public.meal_summary(text, date, text) to anon, authenticated;

-- Fotoğraflar: herkese açık okuma, herkes sadece kendi klasörüne yükler/siler
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('meal-photos', 'meal-photos', true, 5242880,
        array['image/jpeg', 'image/png', 'image/webp']);

create policy "meal-photos: kendi klasörüne yükler" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'meal-photos'
              and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "meal-photos: kendi fotoğrafını siler" on storage.objects
  for delete to authenticated
  using (bucket_id = 'meal-photos'
         and (storage.foldername(name))[1] = (select auth.uid())::text);

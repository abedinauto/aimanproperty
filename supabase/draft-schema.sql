-- DRAFT: for the separate aiman-property Supabase project ONLY.
-- Never run in an AbeDin Auto project. Not executed or tested against a live database.
-- Create the first Auth user in the Dashboard, then manually insert its UUID into ap_admins.
begin;
create table public.ap_admins (
 user_id uuid primary key references auth.users(id) on delete cascade
);
create table public.ap_properties (
 id uuid primary key default gen_random_uuid(),
 title text not null check (char_length(title) between 1 and 120),
 area text not null,
 type text not null,
 purpose text not null check (purpose in ('Beli','Sewa')),
 price numeric(14,2) not null check (price > 0),
 beds integer not null default 0 check (beds >= 0),
 baths integer not null default 0 check (baths >= 0),
 size integer not null default 0 check (size >= 0),
 status text not null default 'Disembunyikan' check (status in ('Tersedia','Ditempah','Terjual','Disewa','Disembunyikan')),
 featured boolean not null default false,
 description text not null default '',
 image text not null default '',
 created_at timestamptz not null default now()
);
create table public.ap_settings (
 id boolean primary key default true check (id),
 brand text not null default 'Agent Property Kelantan by Aiman',
 agent text not null default 'Aiman',
 phone text not null default '01154076176',
 headline text not null default 'Temui hartanah impian anda di Kelantan.',
 intro text not null default 'Beli, jual atau sewa.',
 hero text not null default '', logo text not null default '',
 registration text not null default '',
 promo text not null default '', show_promo boolean not null default false,
 rate numeric not null default 4.2 check(rate between 0 and 30),
 years integer not null default 30 check(years between 1 and 40),
 deposit numeric not null default 10 check(deposit between 0 and 100),
 show_featured boolean not null default true,
 show_favorites boolean not null default true,
 show_faq boolean not null default true,
 show_loan boolean not null default true,
 show_benefits boolean not null default true
);
create table public.ap_content (
 id uuid primary key default gen_random_uuid(),
 kind text not null check(kind in ('faq','benefit')),
 title text not null,
 body text not null,
 position integer not null default 0,
 published boolean not null default false
);
create table public.ap_leads (
 id uuid primary key default gen_random_uuid(),
 property_id uuid references public.ap_properties(id) on delete set null,
 name text not null check(char_length(name) between 1 and 120),
 phone text not null check(phone ~ '^[+]?[0-9]{8,15}$'),
 kind text not null check(kind in ('Daftar minat','Permohonan lawatan','Minta panggilan','Permohonan jual')),
 status text not null default 'Baru' check(status in ('Baru','Dihubungi','Lawatan','Selesai','Tidak berminat')),
 note text not null default '',
 created_at timestamptz not null default now()
);
insert into public.ap_settings(id) values(true);
-- No sample properties or personal data seeded.
alter table public.ap_admins enable row level security;
revoke all on public.ap_admins from public, anon, authenticated;
grant select on public.ap_admins to authenticated;
create policy ap_admin_self on public.ap_admins for select to authenticated
using (user_id = (select auth.uid()));
alter table public.ap_properties enable row level security;
revoke all on public.ap_properties from public, anon, authenticated;
grant select,insert,update,delete on public.ap_properties to authenticated;
create policy ap_properties_admin on public.ap_properties for all to authenticated
using (exists(select 1 from public.ap_admins where user_id=(select auth.uid())))
with check (exists(select 1 from public.ap_admins where user_id=(select auth.uid())));
alter table public.ap_settings enable row level security;
revoke all on public.ap_settings from public, anon, authenticated;
grant select,insert,update,delete on public.ap_settings to authenticated;
create policy ap_settings_admin on public.ap_settings for all to authenticated
using (exists(select 1 from public.ap_admins where user_id=(select auth.uid())))
with check (exists(select 1 from public.ap_admins where user_id=(select auth.uid())));
alter table public.ap_content enable row level security;
revoke all on public.ap_content from public, anon, authenticated;
grant select,insert,update,delete on public.ap_content to authenticated;
create policy ap_content_admin on public.ap_content for all to authenticated
using (exists(select 1 from public.ap_admins where user_id=(select auth.uid())))
with check (exists(select 1 from public.ap_admins where user_id=(select auth.uid())));
alter table public.ap_leads enable row level security;
revoke all on public.ap_leads from public, anon, authenticated;
grant select,insert,update,delete on public.ap_leads to authenticated;
create policy ap_leads_admin on public.ap_leads for all to authenticated
using (exists(select 1 from public.ap_admins where user_id=(select auth.uid())))
with check (exists(select 1 from public.ap_admins where user_id=(select auth.uid())));
grant select on public.ap_properties,public.ap_settings,public.ap_content to anon;
create policy ap_properties_public on public.ap_properties for select to anon,authenticated using(status='Tersedia');
create policy ap_settings_public on public.ap_settings for select to anon,authenticated using(true);
create policy ap_content_public on public.ap_content for select to anon,authenticated using(published);
-- Lead submission is admin-only until a validated, rate-limited public endpoint is implemented.
-- Bucket for published marketing imagery only. Do not store identity documents/customer files here.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('ap-public-images','ap-public-images',true,2097152,array['image/jpeg','image/png','image/webp']);
create policy ap_images_admin_insert on storage.objects for insert to authenticated  with check (bucket_id='ap-public-images' and exists(select 1 from public.ap_admins where user_id=(select auth.uid())));
create policy ap_images_admin_update on storage.objects for update to authenticated using (bucket_id='ap-public-images' and exists(select 1 from public.ap_admins where user_id=(select auth.uid()))) with check (bucket_id='ap-public-images' and exists(select 1 from public.ap_admins where user_id=(select auth.uid())));
create policy ap_images_admin_delete on storage.objects for delete to authenticated using (bucket_id='ap-public-images' and exists(select 1 from public.ap_admins where user_id=(select auth.uid()))) ;
create policy ap_images_admin_select on storage.objects for select to authenticated using (bucket_id='ap-public-images' and exists(select 1 from public.ap_admins where user_id=(select auth.uid()))) ;
commit;

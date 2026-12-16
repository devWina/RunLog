create table public.profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  username text unique,
  photo_path text,
  bio text check (char_length(bio) <= 160),
  birth_date date,
  sex text check (sex in ('male', 'female', 'unspecified')),
  height_cm numeric(5,1) check (height_cm between 80 and 250),
  units text not null default  check (units in ('km','mi')),
  experience text check(experience in ('starting', 'months', 'years', 'seasoned')),
  runs_per_week smallint not null default 3 check (runs_per_week between 1 and 7),
  theme text not null default 'dark' check(theme in ('dark', 'light')), 
  accent text not null default 'volt' check(accent in ('volt', 'ember', 'electric', 'flamingo', 'violet', 'mint' )), 
  time_zone text not null default 'UTC',
  onboarding_done boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
# Runlog: technical design document

| | |
|---|---|
| **Product** | Runlog, a voice journal for your runs (working name) |
| **Document** | Technical design document (TDD) |
| **Version** | 1.0, 3 December 2026 |
| **Status** | Draft, before the build starts |
| **Covers** | Version 1: the phone-only web app (PWA) |
| **Related** | `PLAN.md` (features and phases), `design/mockup.html`, `design/mockup-account.html` |

> **How to use this document.** Parts 1 to 4 describe *what* we're building and how the pieces fit together. Part 5 is the database. Part 6 is the API. Part 7 covers the AI. Part 8 is a **step-by-step backend walkthrough**: lessons you build yourself, with checkpoints, so you learn backend by doing it. Part 9 has reference answers to check your work against, so try each lesson first.

---

## Contents

1. Overview and goals
2. Backend basics in plain language
3. System architecture
4. Frontend: routing and pages
5. Database design
6. API design
7. AI pipeline
8. Backend walkthrough (learn by building)
9. Reference answers
10. Security and privacy
11. Testing
12. Environment, deployment and costs
13. Open questions

---

# 1. Overview and goals

## 1.1 What the app does

After a run, the user opens Runlog and talks about it. The app:

1. saves the **voice recording**
2. **transcribes** it into text
3. uses AI to write a **log entry**: a title, a summary, and fields like distance and time
4. **asks for anything missing** before saving ("I didn't catch your distance")
5. replies like a **coach** who remembers everything the user has said

## 1.2 Goals for version 1

- Phone-only web app, installable to the home screen (a PWA).
- Accounts, onboarding and a profile.
- Voice or typed logging, with AI write-up and gap-filling.
- **Distance, time and pace are logged for every run.** Pace is always worked out, never asked for.
- **The AI never makes up a number.**
- Coach replies, streaks, On this day, weekly recap, quote cards, Ask your log, achievements and insights.
- Everything runs on free tiers.

## 1.3 Not in version 1

- GPS, location tracking, and start or stop run.
- Cadence and heart rate.
- Connections to Strava, Nike Run Club, Health Connect or watches.
- Social features.
- A native app. That comes later, and reuses this backend.

---

# 2. Backend basics in plain language

Read this once before Part 8. Every term here comes up later.

## 2.1 Frontend and backend

- **Frontend:** everything that runs **on the user's phone**: pages, buttons, the recorder. Anyone can inspect frontend code, so **it must never contain secrets**.
- **Backend:** code and data that live **on servers you control**. It stores data, checks who's allowed to do what, and holds secret keys (like your AI API keys).

Runlog's backend has three parts:

| Part | What it is | Where it lives |
|---|---|---|
| **Database** | Tables of data: users, runs, goals | Supabase (Postgres) |
| **File storage** | Big files: voice recordings, profile photos | Supabase Storage |
| **Server code** | Your own functions that call the AI and run checks | Next.js API routes, hosted on Vercel |

## 2.2 Requests and responses (HTTP)

The phone and the server talk through **requests**. Each request has:

- a **method**, which says what kind of action it is:
  - `GET`: read something
  - `POST`: create something or start an action
  - `PATCH`: change part of something
  - `DELETE`: remove something
- a **path**, which says what it's about, like `/api/runs/123/transcribe`
- an optional **body**: data sent along, usually JSON

The server sends back a **response** with a **status code** and usually some JSON:

| Code | Meaning |
|---|---|
| `200 OK` | Worked |
| `201 Created` | Something new was made |
| `400 Bad Request` | The data sent was wrong |
| `401 Unauthorized` | Not logged in |
| `403 Forbidden` | Logged in, but not allowed |
| `404 Not Found` | Doesn't exist |
| `429 Too Many Requests` | Hit a limit |
| `500 Server Error` | The server broke |

## 2.3 API routes

An **API route** is a function on the server that runs when a request arrives at a path. In Next.js, a file at `app/api/runs/[id]/transcribe/route.ts` that exports a `POST` function becomes the endpoint `POST /api/runs/:id/transcribe`. `[id]` is a placeholder for any run id.

## 2.4 Databases, tables and SQL

- A **database** stores data in **tables**. A table is like a spreadsheet: **columns** are the fields, and **rows** are the entries.
- Each row has a **primary key**: a unique id.
- A **foreign key** links rows across tables. For example, `runs.user_id` points at the user who owns the run.
- **SQL** is the language for creating tables and reading or writing data:
  ```sql
  select title, distance_km from runs where user_id = '...' order by recorded_at desc;
  ```
- A **migration** is a SQL file that changes the database's structure. Migrations are saved in the project, so the database can be rebuilt from scratch at any time.

## 2.5 Authentication and sessions

- **Authentication ("auth")** means proving who you are, by logging in.
- After you log in, Supabase gives the browser a **session**: a signed token (a JWT) saying "this is user `abc-123`", stored in a cookie.
- Every request sends that cookie, so the server and the database know who's asking.
- **Authorization** is the next question: *what* you're allowed to do. In Runlog, the answer is "only your own data".

## 2.6 Row Level Security (RLS)

RLS is the key safety feature. It means **the database itself refuses to show or change rows that aren't yours**, even if the frontend asks for them. Each rule is a **policy**, for example: *on `runs`, allow reading a row only where `user_id` equals the logged-in user's id*.

With RLS switched on, the phone can safely read its own runs straight from the database.

## 2.7 Keys and environment variables

| Key | Secret? | Used where |
|---|---|---|
| Supabase URL and **publishable (anon) key** | No. Safe on the phone, because RLS protects the data | Frontend and server |
| Supabase **service role key** | **Yes.** It skips RLS completely | Server only, for admin jobs |
| Groq API key, Gemini API key | **Yes** | Server only |

Secrets live in **environment variables**: a `.env.local` file on your laptop and the project settings on Vercel. They are **never committed to Git**. In Next.js, only variables starting with `NEXT_PUBLIC_` reach the browser.

## 2.8 Storage

Big files don't go in database tables. They go in **storage buckets**, which work like folders in the cloud. The database row stores only the file's **path**, for example `audio/abc-123/run-456.webm`.

---

# 3. System architecture

## 3.1 The big picture

```mermaid
flowchart LR
  Phone["Phone (PWA)<br/>Next.js pages"] -->|"reads own data (RLS)"| DB[("Supabase<br/>Postgres")]
  Phone -->|"uploads audio and photos"| ST[("Supabase<br/>Storage")]
  Phone -->|"actions that need AI or checks"| API["Next.js API routes<br/>on Vercel"]
  API --> DB
  API --> ST
  API -->|"speech to text"| GROQ["Groq Whisper"]
  API -->|"write log, coach, recap, ask"| GEM["Gemini Flash"]
  Phone -->|"sign in"| AUTH["Supabase Auth<br/>(email and Google)"]
```

## 3.2 Who talks to what

| Action | Path it takes | Why |
|---|---|---|
| Show my runs, profile, goals | Phone → database directly | Simple and fast. RLS keeps it safe |
| Edit profile, goals, settings | Phone → database directly | Plain data. RLS checks it's yours |
| Upload a recording or photo | Phone → storage directly | Big files skip the server's 4.5 MB request limit |
| Transcribe, write the log, coach reply, Ask | Phone → **API route** → AI | Needs secret keys, so it must run on the server |
| Fill the gaps and save a run | Phone → **API route** | Server checks values and works out pace |
| Award badges, write recaps | **API route** with the admin key | Users must not be able to give themselves badges |
| Delete account | **API route** with the admin key | Needs admin powers |

**Rule of thumb:** *reads and simple edits go straight to Supabase. Anything with secrets, AI, or rules the user mustn't bypass goes through an API route.*

## 3.3 Logging a run, end to end

```mermaid
sequenceDiagram
  participant P as Phone
  participant S as Storage
  participant A as API route
  participant DB as Database
  participant G as Groq
  participant M as Gemini
  P->>DB: create run (status draft)
  P->>S: upload audio to audio/{user}/{run}.webm
  P->>A: POST /api/runs/{id}/transcribe
  A->>S: download audio
  A->>G: speech to text
  A->>DB: save raw_transcript
  P->>A: POST /api/runs/{id}/extract
  A->>M: transcript to fields (JSON)
  A->>DB: save fields and field_sources (status needs_review)
  A-->>P: fields and list of missing ones
  P->>A: PATCH /api/runs/{id} (gaps filled)
  P->>A: POST /api/runs/{id}/save
  A->>DB: status saved, award badges
  P->>A: POST /api/runs/{id}/coach
  A->>M: write coach reply
  A->>DB: save coach_reply
```

Each step is a **separate short request**. This keeps every request well inside the server's time limit, and if one step fails, the user can retry just that step.

## 3.4 Run status (state machine)

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> uploaded: audio uploaded (or text typed)
  uploaded --> transcribing
  transcribing --> extracting
  extracting --> needs_review
  needs_review --> saved: user confirms
  transcribing --> failed
  extracting --> failed
  failed --> uploaded: retry
  saved --> [*]
```

Typed runs skip transcription and go straight from `uploaded` to `extracting`.

---

# 4. Frontend: routing and pages

## 4.1 How routing works in Next.js

- Each folder in `app/` is a **URL path**. A `page.tsx` file inside it is the screen shown at that path.
- `[id]` folders are **dynamic segments**. `app/runs/[id]/page.tsx` handles `/runs/abc`, `/runs/xyz` and so on.
- Folders in brackets, like `(app)`, are **route groups**. They group pages to share a **layout** (for example, the tab bar) **without** adding to the URL.
- `layout.tsx` wraps every page in its folder. `middleware.ts` runs **before** every request, which is where we check login.

## 4.2 Route groups and layouts

| Group | Layout | Who can enter |
|---|---|---|
| `(public)` | Plain, full screen | Anyone. Logged-in users are sent to `/log` |
| `(onboarding)` | Progress bar, no tab bar | Logged in, onboarding not finished |
| `(app)` | **Bottom tab bar**: Log, Insights, Record, Ask, You | Logged in and onboarded |
| `(focus)` | Full screen, no tab bar, back button | Logged in and onboarded |

## 4.3 Route map

| Route | Screen | Group | Purpose |
|---|---|---|---|
| `/` | — | — | Redirects to `/log` if logged in, otherwise `/welcome` |
| `/welcome` | A1 | public | Brand screen with Create account and Log in |
| `/signup` | A2 | public | Google, or name, email and password |
| `/login` | A3 | public | Email and password, or Google |
| `/forgot-password` | — | public | Sends a reset email |
| `/reset-password` | — | public | Sets a new password from the email link |
| `/auth/callback` | — | public (route handler) | Finishes Google sign-in and email confirmation |
| `/onboarding/about` | B1 | onboarding | Photo, username, date of birth, sex |
| `/onboarding/body` | B2 | onboarding | Height, weight, units |
| `/onboarding/health` | B3 | onboarding | Conditions, notes, coach permission |
| `/onboarding/goals` | B4 | onboarding | Goals and runs per week |
| `/onboarding/finish` | B5 | onboarding | Experience, units, bio, then Start logging |
| `/log` | 01 | app | Home: totals, streak, coach note, recent runs |
| `/log/search` | — | app | Search runs and filter by tag |
| `/insights` | 05 | app | On this day, weekly chart, mood, aches, recap |
| `/insights/recap/[week]` | — | app | A full weekly recap (`week` is like `2026-W49`) |
| `/ask` | 06 | app | Chat with your log |
| `/you` | C1 | app | Your profile |
| `/you/edit` | — | focus | Edit photo, name, username, bio |
| `/you/health` | C2 | focus | Private body and health details |
| `/you/goals` | — | focus | Add, edit or end goals |
| `/you/settings` | 08 | focus | Appearance, units, account, log out, delete account |
| `/record` | 02 | focus | Voice recorder, with Type instead |
| `/record/type` | — | focus | Text box version of the rant |
| `/runs/[id]/processing` | 03 | focus | Writing your log: step-by-step progress |
| `/runs/[id]/review` | D1, D2 | focus | **Fill the gaps**, then Save |
| `/runs/[id]` | 04 | focus | Run detail: audio, summary, transcript, coach |
| `/runs/[id]/edit` | — | focus | Edit any field |
| `/runs/[id]/share` | 07 | focus | Quote card for sharing |

## 4.4 Middleware: who goes where

`middleware.ts` runs on every page request:

1. **Refresh the Supabase session** cookie, so logins don't expire while the app is in use.
2. If **not logged in** and the page isn't public → redirect to `/welcome`.
3. If **logged in** and on a public page (welcome, login, signup) → redirect to `/log`.
4. If **logged in but `onboarding_done = false`** and not on an onboarding page → redirect to `/onboarding/about`.

API routes check the login themselves and return `401` instead of redirecting.

## 4.5 Phone-only gate

- The root layout checks the device in the browser: a touch screen, `(pointer: coarse)`, and a width under 768 px.
- On a laptop it shows **"Runlog is made for your phone"** with a QR code for the current URL.
- **For development**, adding `?desktop=1` to the URL skips the gate (remembered in `localStorage`), so you can work on a laptop.

## 4.6 Pages in detail

Each page lists what it shows, where its data comes from, what the user can do, and its special states.

### `/welcome` (A1)
- **Shows:** the full screen in the accent colour, "TALK. RUN. LOG.", a one-line pitch, and Create account and Log in buttons.
- **Data:** none.
- **Actions:** go to `/signup` or `/login`.

### `/signup` (A2)
- **Shows:** Continue with Google; name, email and password fields; a password strength bar; a link to the terms.
- **Actions:**
  - Google: `supabase.auth.signInWithOAuth({ provider: 'google' })` → Google → `/auth/callback`.
  - Email: `supabase.auth.signUp({ email, password, options: { data: { name } } })`.
- **States:**
  - Email already used → "That email already has an account. Log in instead?"
  - Weak password → message under the field.
  - Email confirmation on → "Check your inbox to confirm".

### `/login` (A3)
- **Actions:** `signInWithPassword`, or Google. On success → `/log` (the middleware sends unfinished users to onboarding).
- **States:** wrong details → "Email or password is wrong." Never say which one.

### `/onboarding/*` (B1 to B5)
- **Shared:** a 5-segment progress bar, back, Skip (except step 1), and Next.
- **Saving:** each step **saves when you press Next**, straight to the database (RLS), so progress survives closing the app.
- **About (B1):**
  - Upload the photo to `avatars/{user_id}/avatar.jpg` and save `photo_path`.
  - The username is checked live for uniqueness: a lowercase query on `profiles.username`.
- **Body (B2):** ruler pickers. Always stored as cm and kg; converted for display if the user picks ft or lb.
- **Health (B3):** chips and a note go into `health_profiles`, along with the `coach_can_use` switch. It shows the privacy note.
- **Goals (B4):** inserts one `goals` row per chosen goal. Runs per week goes to `profiles.runs_per_week`.
- **Finish (B5):** experience, units, bio, then sets `onboarding_done = true` → `/log`.

### `/log` (01)
- **Shows:**
  - Week, Month, Year or All switch, with total distance, run count, average pace and total time.
  - The streak card.
  - A coach note: the latest pattern note.
  - Recent runs.
- **Data:** the user's saved runs for the chosen range (Section 5.6). Streak and totals are worked out from those rows.
- **Empty state:** "Log your first run" with a big Record button.

### `/record` (02)
- **Shows:**
  - The full screen in the accent colour.
  - A timer and a live waveform (Web Audio `AnalyserNode`).
  - Prompt chips: How far? How long? How did it feel? Any pain? Weather?
  - Pause, Stop, Discard, and **Type instead**.
- **How it works:**
  1. Asks for mic permission.
  2. Records with `MediaRecorder` (Chrome gives `audio/webm`, Safari gives `audio/mp4`).
  3. Keeps the audio in memory while recording.
- **On Stop:**
  1. Creates the `runs` row (`status: 'draft'`, `input_type: 'voice'`).
  2. Uploads the audio to `audio/{user_id}/{run_id}.{ext}`.
  3. Sets `audio_path`, `audio_seconds` and `status: 'uploaded'`.
  4. Goes to `/runs/{id}/processing`.
- **Limits:** maximum 10 minutes (warns at 9). Under 3 seconds → "That was very short. Try again?"
- **States:**
  - Mic blocked → instructions to allow it in browser settings.
  - Upload fails → the audio is kept and a Retry button appears.

### `/record/type`
- A large text box (20 to 5,000 characters) → creates the run with `input_type: 'text'`, `raw_transcript` filled and `status: 'uploaded'` → processing.

### `/runs/[id]/processing` (03)
- **Shows:** 4 steps: Audio saved, Transcribed, Writing your log, Coach is reading. While waiting, it shows a quote from the transcript.
- **Logic:**
  1. Calls `POST /transcribe` (voice only).
  2. Then `POST /extract`.
  3. Then goes to `/review`.
  The coach step runs later, after saving.
- **States:** a failed step shows "Something went wrong writing your log" with **Try again**. That repeats only the failed step, and the audio is never lost.

### `/runs/[id]/review` (D1, D2): fill the gaps
- **Shows:** every field with its value and a source label:
  - **You said:** pulled from the rant
  - **You entered:** typed or picked on this screen
  - **Worked out:** pace, from distance and time
- **Required:** **distance and time.** If missing, they show as questions: "I didn't catch your distance. How far did you go?" Each has:
  - a stepper and quick picks (3, 5, 10 km, Same as last run)
  - a mic button to answer by voice (`POST /api/runs/{id}/gap-voice`)
- **Vague values** (the AI marked them `approx`) show "You said *about 5 km*. Is that right?" with Confirm or Change.
- **Optional:** effort (1 to 10) and feeling (5 options), each one tap.
- **Pace** updates live as distance and time change.
- **Save** is enabled once distance and time are filled, **or** the user taps "I didn't track it" (then `is_complete = false`).
- **On Save:** `PATCH /api/runs/{id}` with the edits → `POST /save` → `/runs/{id}`.

### `/runs/[id]` (04)
- **Shows:**
  - Date, time and weather (if mentioned), the title, and big distance, pace, time and effort.
  - An audio player that plays from a **signed URL**, valid for 1 hour.
  - **Summary** and **Transcript** tabs; chips for feeling, tags and aches.
  - The coach reply.
- **Logic:** if `coach_reply` is empty, calls `POST /coach` and shows a typing indicator.
- **Actions:**
  - **Edit** → `/edit`
  - **Share** → `/share`
  - **Delete**: confirm first, then `DELETE /api/runs/{id}`, which removes the row and the audio.

### `/runs/[id]/share` (07)
- Picks a quote: the AI suggests one (stored in `runs.quote`), and the user can choose another sentence.
- The card is drawn **on the phone** with an HTML canvas, using the accent, black or light background.
- **Share** uses the phone's share sheet (`navigator.share` with an image file). **Save** downloads the PNG.
- No backend call is needed.

### `/insights` (05)
- **On this day:** runs on today's date in earlier years, with a play button for the audio.
- **This week:** distance per day (a bar chart).
- **Mood:** share of runs logged as great or good, over the last 30 days.
- **Aches:** each ache with how often it was mentioned this month, plus a simple body map.
- **Weekly recap:** if last week's recap doesn't exist yet, it's made when this page opens (Section 6.4). This "lazy" approach avoids scheduled jobs in version 1.

### `/ask` (06)
- Chat bubbles. Suggestion chips appear when the chat is empty.
- Sends `POST /api/ask` with the question. The answer streams back word by word.
- History is saved in `ask_messages` and the last 50 are shown.
- Answers can link to the runs they mention.

### `/you` (C1)
- Header, photo, name, @username and bio; totals; goal progress bars; personal bests (worked out from runs); and badges.
- **Weight goal** progress shows **only** if `show_weight_goal = true`.

### `/you/health` (C2)
- Body fields, condition chips and notes.
- Privacy switches, and **Delete health data**, which clears `health_profiles` and weight goals.

### `/you/settings` (08)
- Theme and accent (saved to `profiles` so they follow you across devices), units, log out.
- **Delete account:** type DELETE to confirm, then `POST /api/account/delete`.

## 4.7 Frontend libraries

| Need | Library |
|---|---|
| Framework | Next.js (App Router) + TypeScript |
| Styling | Tailwind CSS, with theme colours as CSS variables |
| Supabase in Next.js | `@supabase/supabase-js` + `@supabase/ssr` |
| Form and data validation | `zod` (shared by frontend and API routes) |
| Data fetching and caching | Server Components for first loads; TanStack Query for screens that refresh |
| Icons | Tabler Icons (`@tabler/icons-react`) |
| QR code (desktop gate) | `qrcode` |
| Charts | Hand-made SVG bars (simple), or Recharts |

## 4.8 Folder structure

```text
runlog/
├─ app/
│  ├─ layout.tsx                  # theme, fonts, phone-only gate
│  ├─ manifest.ts                 # PWA: name, icons, colours
│  ├─ page.tsx                    # redirect to /log or /welcome
│  ├─ (public)/welcome|signup|login|forgot-password|reset-password/page.tsx
│  ├─ auth/callback/route.ts
│  ├─ (onboarding)/onboarding/[step]/page.tsx
│  ├─ (app)/layout.tsx            # bottom tab bar
│  ├─ (app)/log|insights|ask|you/page.tsx
│  ├─ (focus)/record/page.tsx
│  ├─ (focus)/runs/[id]/page.tsx | processing | review | edit | share
│  ├─ (focus)/you/edit|health|goals|settings/page.tsx
│  └─ api/
│     ├─ runs/[id]/transcribe/route.ts
│     ├─ runs/[id]/extract/route.ts
│     ├─ runs/[id]/gap-voice/route.ts
│     ├─ runs/[id]/save/route.ts
│     ├─ runs/[id]/coach/route.ts
│     ├─ runs/[id]/route.ts       # PATCH, DELETE
│     ├─ ask/route.ts
│     ├─ recaps/route.ts
│     └─ account/delete/route.ts
├─ lib/
│  ├─ supabase/client.ts          # browser client
│  ├─ supabase/server.ts          # server client (acts as the user)
│  ├─ supabase/admin.ts           # service role client (admin only)
│  ├─ ai.ts                       # every AI call goes through here
│  ├─ prompts/                    # extract.ts, coach.ts, ask.ts, recap.ts
│  ├─ runs.ts                     # pace, units, missing-field logic
│  ├─ achievements.ts             # badge rules
│  ├─ stats.ts                    # streaks, totals, PBs, On this day
│  └─ validation.ts               # zod schemas
├─ components/                    # Button, Field, Chip, Recorder, TabBar…
├─ supabase/migrations/           # 0001_init.sql, 0002_…
├─ middleware.ts
├─ tests/
└─ .env.local                     # secrets, never committed
```

---

# 5. Database design

## 5.1 Tables at a glance

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : has
  AUTH_USERS ||--|| HEALTH_PROFILES : has
  AUTH_USERS ||--o{ GOALS : sets
  AUTH_USERS ||--o{ RUNS : logs
  AUTH_USERS ||--o{ USER_ACHIEVEMENTS : earns
  AUTH_USERS ||--o{ WEEKLY_RECAPS : gets
  AUTH_USERS ||--o{ ASK_MESSAGES : sends
  AUTH_USERS ||--o{ AI_USAGE : uses
  RUNS ||--o{ USER_ACHIEVEMENTS : "earned on"
```

| Table | One row is… | Written by |
|---|---|---|
| `auth.users` | A login account. Supabase manages this table | Supabase Auth |
| `profiles` | A user's public details and settings | The user (RLS) |
| `health_profiles` | A user's private body and health details | The user (RLS) |
| `goals` | One goal (race, weight, faster…) | The user (RLS) |
| `runs` | One logged run | API routes, acting as the user |
| `user_achievements` | One badge earned | Server only (admin key) |
| `weekly_recaps` | One weekly recap | Server only (admin key) |
| `ask_messages` | One chat message in Ask | API route, acting as the user |
| `ai_usage` | AI calls a user made on one day | A database function |

## 5.2 Design decisions

- **Every table links to `auth.users(id)` with `on delete cascade`.** Deleting a user deletes all their rows automatically.
- **Metric units only in the database:** `distance_km`, `duration_sec`, `height_cm`, `weight_kg`. Converting to miles or pounds happens only on screen. This avoids mixing units.
- **Pace is a generated column.** The database works it out from distance and time, so it can never be wrong or out of date.
- **Health data has its own table** (`health_profiles`). It can't leak through anything that reads `profiles`, and deleting health data is one simple action.
- **`field_sources`** records where each value came from (`said`, `entered` or `computed`), which drives the labels on the review screen.
- **Timestamps use `timestamptz`** (time with a time zone). `profiles.time_zone` stores the user's zone, so weeks and "today" match where they live.

## 5.3 Columns

### `profiles`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid, primary key | Same as `auth.users.id` |
| `name` | text | Required |
| `username` | text, unique | Lowercase, 3 to 20 characters: a to z, 0 to 9, `.`, `_` |
| `photo_path` | text | Path in the `avatars` bucket |
| `bio` | text | Up to 160 characters |
| `birth_date` | date | Age is worked out from this |
| `sex` | text | `female`, `male` or `unspecified` |
| `height_cm` | numeric | |
| `units` | text | `km` or `mi` |
| `experience` | text | `starting`, `months`, `years` or `seasoned` |
| `runs_per_week` | smallint | 1 to 7, default 3. Drives the streak |
| `theme` | text | `dark` or `light` |
| `accent` | text | `volt`, `ember`, `electric`, `flamingo`, `violet` or `mint` |
| `time_zone` | text | For example `Europe/London` |
| `onboarding_done` | boolean | |
| `created_at`, `updated_at` | timestamptz | |

### `health_profiles`

| Column | Type | Notes |
|---|---|---|
| `user_id` | uuid, primary key | |
| `weight_kg` | numeric | Current weight |
| `conditions` | text[] | For example `{asthma, knee}` |
| `notes` | text | Free text |
| `coach_can_use` | boolean | Default true |
| `show_weight_goal` | boolean | Default false |
| `updated_at` | timestamptz | |

### `goals`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid, primary key | |
| `user_id` | uuid | |
| `type` | text | `race`, `weight`, `faster`, `consistent` or `wellbeing` |
| `race_distance_km` | numeric | For race goals (21.1 for a half) |
| `target_date` | date | Race day, or the date to hit the target |
| `start_value`, `target_value` | numeric | For example weight 75 → 66 |
| `active` | boolean | |
| `created_at` | timestamptz | |

### `runs`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid, primary key | |
| `user_id` | uuid | |
| `recorded_at` | timestamptz | When it was logged |
| `input_type` | text | `voice` or `text` |
| `audio_path`, `audio_seconds` | text, int | Voice only |
| `raw_transcript` | text | Exactly what was said or typed |
| `title`, `summary`, `quote` | text | Written by the AI |
| `distance_km` | numeric(6,2) | Between 0 and 500 |
| `duration_sec` | int | Over 0 |
| `pace_sec_per_km` | numeric, **generated** | `duration_sec / distance_km` |
| `effort` | smallint | 1 to 10 |
| `feeling` | text | `great`, `good`, `okay`, `rough` or `awful` |
| `aches`, `tags` | text[] | |
| `weather`, `place` | text | Only if mentioned |
| `field_sources` | jsonb | `{"distance_km":"said","duration_sec":"entered"}` |
| `approx_fields` | text[] | Fields the user said vaguely and must confirm |
| `coach_reply` | text | |
| `is_complete` | boolean, **generated** | True when distance and time are both set |
| `status` | text | `draft`, `uploaded`, `transcribing`, `extracting`, `needs_review`, `saved` or `failed` |
| `error` | text | The last error, for retries |
| `created_at`, `updated_at` | timestamptz | |

### `user_achievements`, `weekly_recaps`, `ask_messages`, `ai_usage`

| Table | Columns |
|---|---|
| `user_achievements` | `user_id`, `badge_key`, `run_id`, `earned_at`. Primary key (`user_id`, `badge_key`) |
| `weekly_recaps` | `id`, `user_id`, `week_start` (a Monday), `body`, `stats` (jsonb), `created_at`. Unique (`user_id`, `week_start`) |
| `ask_messages` | `id`, `user_id`, `role` (`user` or `assistant`), `content`, `run_ids` (uuid[]), `created_at` |
| `ai_usage` | `user_id`, `day`, `calls`. Primary key (`user_id`, `day`) |

## 5.4 Security rules (RLS)

| Table | Select | Insert | Update | Delete |
|---|---|---|---|---|
| `profiles` | own | own (made by a trigger at signup) | own | via account deletion |
| `health_profiles` | own | own | own | own |
| `goals` | own | own | own | own |
| `runs` | own | own | own | own |
| `user_achievements` | own | **server only** | **server only** | **server only** |
| `weekly_recaps` | own | **server only** | **server only** | **server only** |
| `ask_messages` | own | own | — | own |
| `ai_usage` | — | through the `use_ai_credit()` function only | through the function only | — |

"Server only" means there is **no policy** for that action. Normal users can't do it, and only the service role key (which skips RLS) can.

## 5.5 Storage buckets

| Bucket | Public? | Path | Rules |
|---|---|---|---|
| `audio` | **Private** | `{user_id}/{run_id}.webm` or `.mp4` | Users can read, upload and delete only inside their own `{user_id}/` folder. Playback uses signed URLs |
| `avatars` | Public read | `{user_id}/avatar.jpg` | Users can upload and replace only inside their own folder |

## 5.6 Queries the app needs

| Need | How |
|---|---|
| Runs in a range | `runs` where `status = 'saved'` and `recorded_at` in the range, ordered newest first |
| Totals | Sum of distance and duration, a count, and average pace (total seconds ÷ total km) over those rows |
| Streak | Group saved runs by week (Monday start, in the user's time zone). Count back from this week while each week has at least `runs_per_week` runs. **This week counts if it's already met, or isn't over yet** |
| On this day | Saved runs where the month and day equal today's and the year is earlier |
| Personal bests | Fastest pace among runs of at least 5 km and at least 10 km, the longest distance, and the best pace overall |
| Aches this month | Unnest `aches` over the month's runs, then count each one |
| Search | `title`, `summary` and `raw_transcript` with `ilike '%word%'`, plus `tags @> '{hills}'` |

Index: `(user_id, recorded_at desc)` on `runs`. Every list query uses it.

---

# 6. API design

## 6.1 Shared rules for every route

1. **Check the login.** Create the server Supabase client from the request's cookies and call `getUser()`. If there's no user → `401`.
2. **Check the input** with a `zod` schema. If it's invalid → `400` with a clear message.
3. **Check ownership.** Load the run *with the user's client*. RLS hides other people's runs, so a missing row → `404`.
4. **Check the AI limit** (AI routes only): call `use_ai_credit()`. If it's over the limit → `429` with "You've hit today's AI limit. Try again tomorrow."
5. **Always return JSON:** `{ data }` on success, `{ error: { code, message } }` on failure.
6. **Never return secrets** or raw AI provider errors. Log them on the server and send back a friendly message.

## 6.2 Endpoints

| Method and path | Body | Does | Returns |
|---|---|---|---|
| `POST /api/runs/:id/transcribe` | — | Status → `transcribing`. Downloads the audio, sends it to Groq Whisper, saves `raw_transcript`, status → `extracting` | `{ transcript }` |
| `POST /api/runs/:id/extract` | — | Sends the transcript, the user's units and their last run to Gemini. Validates the JSON, converts units, sets `field_sources` and `approx_fields`, status → `needs_review` | `{ run, missing: ["duration_sec"], approx: ["distance_km"] }` |
| `POST /api/runs/:id/gap-voice` | Audio file (multipart), under 1 MB | Transcribes a short answer and extracts **only** the missing fields. Doesn't save | `{ values: { duration_sec: 1800 } }` |
| `PATCH /api/runs/:id` | `{ distance_km?, duration_sec?, effort?, feeling?, title?, summary?, aches?, tags?, weather?, place? }` | Validates and saves. Marks changed numbers as `entered` and removes them from `approx_fields` | `{ run }` |
| `POST /api/runs/:id/save` | `{ untracked?: boolean }` | Requires distance and time unless `untracked`. Status → `saved`, then checks achievements | `{ run, newBadges: [...] }` |
| `POST /api/runs/:id/coach` | — | Builds the coach context (Section 7.4), calls Gemini, saves `coach_reply`. Does nothing if a reply already exists | `{ coach_reply }` |
| `DELETE /api/runs/:id` | — | Deletes the audio file, then the row | `204` |
| `POST /api/ask` | `{ question }` | Saves the question, gathers the user's runs, asks Gemini, **streams** the answer, saves it | A text stream |
| `POST /api/recaps` | `{ week_start }` | If missing, writes the recap for that week (admin key to insert) | `{ recap }` |
| `POST /api/account/delete` | `{ confirm: "DELETE" }` | Deletes the user's storage folders, then `auth.admin.deleteUser`. Every table row goes with it (cascade) | `204` |

**Done directly from the phone with RLS, so no API route is needed:** reading runs, profile and goals; editing profile, health, goals and settings; uploading photos and audio; creating the draft run; reading badges and recaps; deleting health data.

## 6.3 Errors and retries

- On failure, the route sets `status = 'failed'` and fills `error`. The processing screen shows **Try again**, which calls the same step again.
- AI calls retry **once** automatically after 2 seconds on a `429` or `5xx` from the provider, then give up with a friendly message.
- Steps are **safe to repeat**: transcribe overwrites the transcript, and extract overwrites the fields. Retrying never creates duplicates.

## 6.4 Weekly recap without scheduled jobs

Version 1 writes recaps **lazily**:

1. `/insights` checks whether a recap exists for last week.
2. If it doesn't, and the user ran last week, it calls `POST /api/recaps`.

This avoids cron jobs. Later, a Vercel Cron job can make recaps every Monday instead.

## 6.5 Limits

| Limit | Value |
|---|---|
| Recording length | 10 minutes |
| Typed rant | 20 to 5,000 characters |
| AI calls per user per day | 60 (about 10 runs plus Ask). Set in `use_ai_credit()` |
| Profile photo | Under 5 MB, resized to 512 px on the phone before uploading |

---

# 7. AI pipeline

## 7.1 Providers, all behind `lib/ai.ts`

| Function | Provider | Model |
|---|---|---|
| `transcribe(audio)` | Groq | `whisper-large-v3-turbo` |
| `extractRun(transcript, context)` | Gemini | Current free Flash model |
| `coachReply(context)` | Gemini | Current free Flash model |
| `answerAsk(question, runs)` | Gemini | Current free Flash model, streamed |
| `writeRecap(weekRuns)` | Gemini | Current free Flash model |

The rest of the app only calls these five functions. To switch provider, edit `lib/ai.ts` and nothing else.

## 7.2 Transcription

- Send the audio file to Groq's transcription endpoint, with `language` left on auto-detect.
- Use `response_format: "verbose_json"` to also get word timings, which a later version can use to highlight words during playback.
- Save the text **exactly as returned**. It's the user's own words.

## 7.3 Extraction: turning a rant into fields

**The rules given to the AI:**
1. Extract **only** what the runner actually said. **Never guess or estimate a number.**
2. If a value was said vaguely ("about 5K", "around half an hour", "5 or 6 K"), return it with `certainty: "approx"`.
3. Turn spoken numbers into figures: "five and a half K" → 5.5 km, "half an hour" → 1,800 seconds.
4. "Same as last time" uses the last run's value, which is passed in as context. It's marked `approx`, so the user confirms it.
5. Don't work out pace. The app does that.
6. Title: up to 6 words, in the runner's style. Summary: 2 to 4 sentences, past tense, second person ("You…"). Quote: the most quotable sentence, copied word for word.

**Output shape (JSON schema given to Gemini):**

```json
{
  "title": "string",
  "summary": "string",
  "quote": "string | null",
  "distance": { "value": "number", "unit": "km | mi | m", "certainty": "exact | approx" },
  "duration": { "seconds": "number", "certainty": "exact | approx" },
  "effort": "integer 1-10 | null",
  "feeling": "great | good | okay | rough | awful | null",
  "aches": ["string"],
  "weather": "string | null",
  "place": "string | null",
  "tags": ["easy | long run | intervals | hills | tempo | race | recovery | trail | treadmill"]
}
```

`distance` and `duration` are `null` when not mentioned.

**After the AI answers, the server:**
1. **Validates** the JSON with zod. If it's invalid → retry once → fail with a friendly error.
2. **Converts** to km and seconds, and **range-checks**: distance from 0.1 to 500 km, duration from 1 minute to 24 hours, and pace from 2:30 to 20:00 per km. A value outside the range becomes *approx*, so the user confirms it.
3. **Builds** `field_sources` (each found value → `said`), `approx_fields`, and the `missing` list (distance and time if null).

## 7.4 Coach reply

**Context sent:**
- This run's fields and summary.
- The last 10 runs: date, distance, pace, feeling and aches.
- Active goals and days until the race.
- Experience level.
- Health conditions and notes, **only if `coach_can_use = true`**.

**Rules:**
- 2 to 3 sentences.
- Specific to what the runner said.
- Mention a pattern only if it really appears in the data ("third mention of your left calf this month").
- Never invent numbers.
- **No medical advice.** For pain, suggest rest, or a professional if it keeps coming back.
- Warm and direct, not cheesy.

## 7.5 Ask your log

- Send the question with a compact table of **all the user's saved runs**: date, distance, time, pace, feeling, aches, tags and summary.
  - About 60 tokens per run, so 1,000 runs is about 60,000 tokens. Gemini Flash handles that easily.
- **Rule:** answer only from this data, cite run dates, and say "I can't find that in your log" when it isn't there.
- **Later**, if logs grow very large, switch to a search step first (Postgres full-text search or `pgvector` embeddings).

## 7.6 Weekly recap

- **Input:** last week's runs and totals.
- **Output:** a short headline plus 3 to 5 sentences: the highlights, how it felt, any patterns, and progress towards goals.
- Stats are saved separately in `stats` (jsonb), so numbers on the recap screen come from the database, not the AI.

## 7.7 Achievements (plain code, not AI)

Rules live in `lib/achievements.ts` and are checked on every save:

| Badge key | Earned when |
|---|---|
| `first_log` | First saved run |
| `first_5k`, `first_10k`, `first_half` | First run of at least 5, 10 or 21.1 km |
| `rain_runner` | 5 runs where weather or tags mention rain |
| `early_bird` | 5 runs logged before 8 am local time |
| `streak_4`, `streak_12` | A weekly streak of 4 or 12 weeks |
| `never_again` | "never again" appears in 5 or more transcripts |
| `chatterbox` | 25 voice logs |
| `century` | 100 km total |

---

# 8. Backend walkthrough (learn by building)

> **How this works.** Each lesson has a **goal**, the **ideas** you'll learn, the **steps**, a **checkpoint** to prove it works, and **common mistakes**. The "Who" line says whether it's a good one to do yourself, to do together, or to hand to Claude. Try the "you" lessons first, then compare with Part 9. When stuck, paste the error and what you tried.

## Lesson 0: Tools and accounts
- **Who:** you
- **Goal:** everything installed and every account ready.
- **Steps:**
  1. Install Node.js 20+, VS Code and Git. Create a GitHub account.
  2. Create free accounts:
     - **Supabase:** make a project called `runlog` and save the database password.
     - **Vercel:** sign up with GitHub.
     - **Groq:** create an API key.
     - **Google AI Studio:** create a Gemini API key.
  3. Install the Supabase CLI. It lets you write migrations as files: `npx supabase init`, then `npx supabase link`.
- **Checkpoint:** you can open your Supabase dashboard and see the empty Table Editor.

## Lesson 1: Your first table (profiles)
- **Who:** you
- **Ideas:** tables, columns, types, primary keys, migrations.
- **Steps:**
  1. Create `supabase/migrations/0001_profiles.sql`.
  2. Write `create table public.profiles (...)` using the columns in Section 5.3. Use `check` rules for `units`, `theme` and `sex`.
  3. Push it with `npx supabase db push`.
- **Checkpoint:** the `profiles` table appears in the Table Editor, and you can add a row by hand.
- **Common mistakes:**
  - Forgetting `references auth.users(id) on delete cascade` on `id`.
  - Using `timestamp` instead of `timestamptz`.

## Lesson 2: Make a profile at signup (trigger)
- **Who:** you, with help
- **Ideas:** database functions and triggers; `security definer`.
- **Steps:** write a function `handle_new_user()` that inserts a `profiles` row (and a `health_profiles` row) whenever a row is added to `auth.users`. Take `name` from the signup metadata.
- **Checkpoint:** create a user in Authentication → Users, and their profile row appears by itself.
- **Common mistakes:**
  - Forgetting `security definer`, so the function isn't allowed to write.
  - Not setting `search_path`.

## Lesson 3: Lock it down (RLS)
- **Who:** you. **This is the most important lesson.**
- **Ideas:** Row Level Security, policies, `auth.uid()`.
- **Steps:**
  1. `alter table ... enable row level security` on every table.
  2. Write *select*, *insert*, *update* and *delete* policies so users see only their own rows.
- **Checkpoint:** in the SQL editor, choose **"Run as"** two different test users. Each sees only their own profile.
- **Common mistakes:**
  - Enabling RLS with **no** policies: then nobody can read anything (that's safe, just confusing).
  - Writing `using (true)`: then everybody can read everything (that's dangerous).

## Lesson 4: The rest of the tables
- **Who:** you
- **Steps:**
  1. Migration `0002_core.sql`: `health_profiles`, `goals`, `runs` (with the **generated columns** for pace and `is_complete`), `user_achievements`, `weekly_recaps`, `ask_messages`, `ai_usage`, the index, and RLS for all of them.
  2. Add the `use_ai_credit()` function.
- **Checkpoint:**
  - Insert a run with `distance_km = 5` and `duration_sec = 1500`. `pace_sec_per_km` should show 300 (5:00 per km) by itself.
  - Insert distance 0: the check rule should refuse it.

## Lesson 5: Storage buckets and rules
- **Who:** you
- **Ideas:** buckets, folder-based policies, signed URLs.
- **Steps:**
  1. Create the `audio` bucket (private) and the `avatars` bucket (public).
  2. Write storage policies with `(storage.foldername(name))[1] = auth.uid()::text`.
- **Checkpoint:** a test user can upload to their own folder, and gets an error uploading to someone else's.

## Lesson 6: Auth in Next.js
- **Who:** together
- **Ideas:** browser vs server Supabase clients, cookies, middleware, OAuth callback.
- **Steps:**
  1. Create `lib/supabase/client.ts` (browser) and `lib/supabase/server.ts` (server) with `@supabase/ssr`.
  2. Write `middleware.ts` (Section 4.4).
  3. Build `/signup` and `/login`, and `/auth/callback` for Google.
  4. Turn on the Google provider in Supabase. It needs a Google Cloud OAuth client ID.
- **Checkpoint:** sign up, log out, log in, and refresh. You stay logged in, and `/log` redirects to `/welcome` when you're logged out.
- **Common mistakes:**
  - Using `getSession()` on the server to trust a user. Use **`getUser()`**, which checks with Supabase.
  - Forgetting to add the callback URL in Supabase's redirect list.

## Lesson 7: Onboarding and profile, with no API routes
- **Who:** you
- **Ideas:** reading and writing straight from the phone, safely, with RLS; uploading a file.
- **Steps:**
  1. Onboarding pages update `profiles`, `health_profiles` and `goals` with the browser client.
  2. Upload the avatar and save `photo_path`.
  3. Live username check.
  4. Set `onboarding_done`.
- **Checkpoint:** a new account goes through all 5 steps, and the profile page shows the data.

## Lesson 8: Your first API route (transcribe)
- **Who:** you, with help
- **Ideas:** route handlers, secrets in env vars, calling a third-party API, status codes.
- **Steps:**
  1. Put `GROQ_API_KEY` in `.env.local`.
  2. Write `app/api/runs/[id]/transcribe/route.ts`:
     1. check the user
     2. load the run
     3. download the audio
     4. send it to Groq
     5. save the transcript
     6. return JSON
  3. Follow the shared rules in Section 6.1.
- **Checkpoint:** recording on your phone and calling the route saves the transcript on the run.
- **Common mistakes:**
  - Calling Groq from the browser, which exposes the key.
  - Not handling a missing `audio_path`.

## Lesson 9: Extraction with Gemini
- **Who:** together
- **Ideas:** prompts, structured JSON output, validating AI output with zod, unit conversion.
- **Steps:**
  1. Put `GEMINI_API_KEY` in `.env.local`.
  2. In `lib/ai.ts`, add `extractRun()` using the schema in Section 7.3.
  3. In `lib/runs.ts`, write `normaliseExtraction()`: convert units, range-check, build `field_sources` and `missing`. **Write tests for it first** (Part 11).
- **Checkpoint:** each sample transcript in `tests/fixtures/` gives the expected fields, and nothing invented.

## Lesson 10: Fill the gaps and save
- **Who:** you
- **Steps:** build `PATCH /api/runs/:id` and `POST /api/runs/:id/save` (Section 6.2).
- **Checkpoint:**
  - Saving without time fails with `400`.
  - With `untracked: true` it saves, with `is_complete = false`.

## Lesson 11: Coach, stats and badges
- **Who:** together
- **Steps:**
  1. `POST /coach` with context building.
  2. `lib/stats.ts` (streak, totals, PBs, On this day).
  3. `lib/achievements.ts`, using the **admin client** to insert badges.
- **Checkpoint:** the unit tests for the streak pass, including the cases "this week isn't over" and "missed a week".

## Lesson 12: Ask and recaps
- **Who:** Claude, with you reviewing
- **Steps:** a streamed `POST /api/ask`; lazy `POST /api/recaps`.

## Lesson 13: Hardening
- **Who:** together
- **Steps:**
  - AI rate limits.
  - Friendly errors.
  - Delete run removes its audio; delete account.
  - Check every table has RLS: the Supabase **Security Advisor** in the dashboard flags gaps.
  - Write a privacy policy page.
- **Checkpoint:** log in as user B, try to read user A's run id through the API and directly. Both must fail.

---

# 9. Reference answers

> Try each lesson before reading its answer. These are complete and safe to run, but writing them yourself is how you learn.

## 9.1 Lesson 1, 2 and 4: tables, trigger and AI limit

```sql
-- 0001_init.sql

create table public.profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  name            text not null,
  username        text unique check (username ~ '^[a-z0-9._]{3,20}$'),
  photo_path      text,
  bio             text check (char_length(bio) <= 160),
  birth_date      date,
  sex             text check (sex in ('female','male','unspecified')),
  height_cm       numeric(5,1) check (height_cm between 80 and 250),
  units           text not null default 'km' check (units in ('km','mi')),
  experience      text check (experience in ('starting','months','years','seasoned')),
  runs_per_week   smallint not null default 3 check (runs_per_week between 1 and 7),
  theme           text not null default 'dark' check (theme in ('dark','light')),
  accent          text not null default 'volt'
                  check (accent in ('volt','ember','electric','flamingo','violet','mint')),
  time_zone       text not null default 'UTC',
  onboarding_done boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create table public.health_profiles (
  user_id          uuid primary key references auth.users(id) on delete cascade,
  weight_kg        numeric(5,1) check (weight_kg between 25 and 350),
  conditions       text[] not null default '{}',
  notes            text check (char_length(notes) <= 1000),
  coach_can_use    boolean not null default true,
  show_weight_goal boolean not null default false,
  updated_at       timestamptz not null default now()
);

create table public.goals (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users(id) on delete cascade,
  type             text not null check (type in ('race','weight','faster','consistent','wellbeing')),
  race_distance_km numeric(6,2),
  target_date      date,
  start_value      numeric,
  target_value     numeric,
  active           boolean not null default true,
  created_at       timestamptz not null default now()
);

create table public.runs (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references auth.users(id) on delete cascade,
  recorded_at     timestamptz not null default now(),
  input_type      text not null check (input_type in ('voice','text')),
  audio_path      text,
  audio_seconds   int check (audio_seconds between 0 and 600),
  raw_transcript  text,
  title           text,
  summary         text,
  quote           text,
  distance_km     numeric(6,2) check (distance_km > 0 and distance_km <= 500),
  duration_sec    int check (duration_sec > 0 and duration_sec <= 86400),
  pace_sec_per_km numeric generated always as (
                    case when distance_km > 0 and duration_sec > 0
                         then round(duration_sec / distance_km) end
                  ) stored,
  effort          smallint check (effort between 1 and 10),
  feeling         text check (feeling in ('great','good','okay','rough','awful')),
  aches           text[] not null default '{}',
  tags            text[] not null default '{}',
  weather         text,
  place           text,
  field_sources   jsonb not null default '{}'::jsonb,
  approx_fields   text[] not null default '{}',
  coach_reply     text,
  is_complete     boolean generated always as (
                    distance_km is not null and duration_sec is not null
                  ) stored,
  status          text not null default 'draft' check (status in
                    ('draft','uploaded','transcribing','extracting','needs_review','saved','failed')),
  error           text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index runs_user_recorded_idx on public.runs (user_id, recorded_at desc);

create table public.user_achievements (
  user_id   uuid not null references auth.users(id) on delete cascade,
  badge_key text not null,
  run_id    uuid references public.runs(id) on delete set null,
  earned_at timestamptz not null default now(),
  primary key (user_id, badge_key)
);

create table public.weekly_recaps (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users(id) on delete cascade,
  week_start date not null,
  body       text not null,
  stats      jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (user_id, week_start)
);

create table public.ask_messages (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users(id) on delete cascade,
  role       text not null check (role in ('user','assistant')),
  content    text not null,
  run_ids    uuid[] not null default '{}',
  created_at timestamptz not null default now()
);

create table public.ai_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  day     date not null default current_date,
  calls   int not null default 0,
  primary key (user_id, day)
);

-- Lesson 2: make a profile and a health row when someone signs up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name',
             new.raw_user_meta_data ->> 'full_name',
             'Runner')
  );
  insert into public.health_profiles (user_id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Lesson 4: daily AI limit. Returns true if the user still has calls left today.
create or replace function public.use_ai_credit(max_per_day int default 60)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  used int;
begin
  if auth.uid() is null then
    return false;
  end if;
  insert into public.ai_usage (user_id, day, calls)
  values (auth.uid(), current_date, 1)
  on conflict (user_id, day)
  do update set calls = public.ai_usage.calls + 1
  returning calls into used;
  return used <= max_per_day;
end;
$$;

revoke execute on function public.use_ai_credit(int) from anon, public;
grant execute on function public.use_ai_credit(int) to authenticated;
```

## 9.2 Lesson 3: RLS policies

```sql
-- Turn on RLS everywhere
alter table public.profiles          enable row level security;
alter table public.health_profiles   enable row level security;
alter table public.goals             enable row level security;
alter table public.runs              enable row level security;
alter table public.user_achievements enable row level security;
alter table public.weekly_recaps     enable row level security;
alter table public.ask_messages      enable row level security;
alter table public.ai_usage          enable row level security;

-- Own rows only. (select auth.uid()) is the faster form Supabase recommends.
create policy "profiles: own" on public.profiles
  for all to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create policy "health: own" on public.health_profiles
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "goals: own" on public.goals
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "runs: own" on public.runs
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Read only. Badges and recaps are written by the server with the service role key.
create policy "achievements: read own" on public.user_achievements
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "recaps: read own" on public.weekly_recaps
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "ask: read own" on public.ask_messages
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "ask: insert own" on public.ask_messages
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "ask: delete own" on public.ask_messages
  for delete to authenticated
  using ((select auth.uid()) = user_id);

-- ai_usage has no policies on purpose: only use_ai_credit() touches it.
```

## 9.3 Lesson 5: storage policies

```sql
-- Create the buckets first in the dashboard: audio (private), avatars (public).

create policy "audio: read own" on storage.objects
  for select to authenticated
  using (bucket_id = 'audio' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "audio: upload own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'audio' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "audio: delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'audio' and (storage.foldername(name))[1] = (select auth.uid())::text);

-- Needed so a user can replace their photo (an "upsert" checks for the old file first).
create policy "avatars: read own" on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "avatars: upload own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "avatars: replace own" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "avatars: delete own" on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
```

## 9.4 Lesson 8: shape of an API route

This is a sketch to show the structure. Check the request format against Groq's current docs when you build it.

```ts
// app/api/runs/[id]/transcribe/route.ts
import { NextResponse } from "next/server";
import { createServerSupabase } from "@/lib/supabase/server";
import { transcribe } from "@/lib/ai";

export async function POST(_req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const supabase = await createServerSupabase();

  // 1. Who is asking?
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: { code: "unauthorized", message: "Log in first." } }, { status: 401 });

  // 2. Is it their run? (RLS hides other people's rows, so null means 404)
  const { data: run } = await supabase.from("runs").select("id, audio_path, status").eq("id", id).single();
  if (!run) return NextResponse.json({ error: { code: "not_found", message: "Run not found." } }, { status: 404 });
  if (!run.audio_path) return NextResponse.json({ error: { code: "no_audio", message: "This run has no recording." } }, { status: 400 });

  // 3. Daily AI limit
  const { data: allowed } = await supabase.rpc("use_ai_credit");
  if (!allowed) return NextResponse.json({ error: { code: "limit", message: "You've hit today's AI limit. Try again tomorrow." } }, { status: 429 });

  await supabase.from("runs").update({ status: "transcribing", error: null }).eq("id", id);

  try {
    // 4. Download the audio and transcribe it
    const { data: file, error } = await supabase.storage.from("audio").download(run.audio_path);
    if (error || !file) throw new Error("download failed");
    const text = await transcribe(file, run.audio_path);

    // 5. Save and move on
    await supabase.from("runs").update({ raw_transcript: text, status: "extracting" }).eq("id", id);
    return NextResponse.json({ data: { transcript: text } });
  } catch (err) {
    console.error("transcribe failed", id, err);
    await supabase.from("runs").update({ status: "failed", error: "transcribe" }).eq("id", id);
    return NextResponse.json({ error: { code: "ai_failed", message: "Couldn't transcribe that. Try again." } }, { status: 502 });
  }
}
```

```ts
// lib/ai.ts: transcription. Groq offers an OpenAI-style endpoint.
export async function transcribe(audio: Blob, filename: string): Promise<string> {
  const form = new FormData();
  form.append("file", audio, filename);
  form.append("model", "whisper-large-v3-turbo");
  form.append("response_format", "json");

  const res = await fetch("https://api.groq.com/openai/v1/audio/transcriptions", {
    method: "POST",
    headers: { Authorization: `Bearer ${process.env.GROQ_API_KEY}` },
    body: form,
  });
  if (!res.ok) throw new Error(`groq ${res.status}`);
  const json = await res.json();
  return json.text as string;
}
```

---

# 10. Security and privacy

| Risk | Protection |
|---|---|
| Someone reads another user's runs | RLS on every table; storage policies by folder; API routes use the user's own client |
| A secret key leaks | Secrets only in server env vars, never `NEXT_PUBLIC_`; `.env.local` in `.gitignore` |
| A user gives themselves badges | No insert policy, so only the server with the admin key can write badges |
| AI bills or abuse | `use_ai_credit()` daily limit; length limits on recordings and text |
| Health data exposure | Its own table; never included in public profile queries; sent to the AI only if `coach_can_use`; one-tap delete |
| Bad data from the AI | zod validation and range checks; vague values must be confirmed |
| Session theft | Supabase cookies are `httpOnly`; HTTPS only; `getUser()` on the server |

**Privacy policy must say:**
- what is collected: voice, transcripts, profile and health details
- why it's collected
- that audio is sent to Groq and text to Google Gemini for processing, and that the Gemini free tier may use prompts to improve Google's products
- how to delete data
- the contact email

**Health data is sensitive** under laws like the UK and EU GDPR. Ask for clear consent on the health step, keep it optional, and make deletion easy.

---

# 11. Testing

| Layer | Tool | What |
|---|---|---|
| Unit tests | Vitest | `lib/runs.ts` (units, pace, missing fields), `lib/stats.ts` (streaks, PBs, On this day), `lib/achievements.ts` |
| AI extraction | Vitest + saved transcripts in `tests/fixtures/` | 20 real-style rants with expected fields. Run them by hand when the prompt changes, not on every save, because each run uses AI calls |
| Security | SQL tests in the Supabase SQL editor, or Vitest against a test project | User B can't select, update or delete user A's rows or files |
| End to end | Playwright with a phone viewport | Sign up → onboard → type a rant → fill gaps → save → see it on `/log` |
| Real phones | Your Android phone, plus an iPhone if you can borrow one | Mic permission, recording formats, install to home screen |

**Test-first suggestion for learning:** write the tests for `paceFromDistanceAndTime()` and `weeklyStreak()` before writing the functions. They're small, have clear right answers, and are easy to get subtly wrong.

---

# 12. Environment, deployment and costs

## 12.1 Environment variables

| Name | Where | Secret |
|---|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | Phone and server | No |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` (the anon key) | Phone and server | No |
| `SUPABASE_SERVICE_ROLE_KEY` | Server only | **Yes** |
| `GROQ_API_KEY` | Server only | **Yes** |
| `GEMINI_API_KEY` | Server only | **Yes** |
| `NEXT_PUBLIC_SITE_URL` | Both | No |

## 12.2 Environments

| Name | Database | App URL |
|---|---|---|
| Local | Your Supabase project (or a local one with `npx supabase start`) | `http://localhost:3000`. Open it on your phone with your laptop's IP address, or deploy a preview |
| Preview | Same project, test data | Vercel preview URL for each branch |
| Production | A separate Supabase project once real users arrive | `runlog.app` (example) |

> **Testing the mic on your phone needs HTTPS.** Phone browsers only allow microphone access on secure (`https`) pages, so test on the Vercel preview URL.

## 12.3 Free-tier limits to watch

| Service | Watch for |
|---|---|
| Supabase | Free projects pause after about a week of no use. Limited database and storage size |
| Vercel | Function time limits per request, which is why the pipeline is split into steps. 4.5 MB request body |
| Groq | Requests per minute and audio hours per day |
| Gemini | Per-minute and per-day limits shown in AI Studio. The free tier may use data to improve Google's products |

Check each provider's current limits when you sign up, because they change.

---

# 13. Open questions

1. **App name:** is "Runlog" the final name? The domain and the PWA name depend on it.
2. **Email confirmation:** require it at signup (safer) or skip it during testing (faster)?
3. **Avatars:** public bucket (simpler) or private with signed URLs (more private)? Version 1 has no social features, so public is fine for now.
4. **Data retention:** keep audio forever, or offer "delete audio after 1 year, keep the transcript"?
5. **Languages:** English only at first, or allow any language Whisper detects?


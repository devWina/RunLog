# Runlog: product and build plan

*Working name. Last updated 3 December 2026.*

## What it is

**A voice journal for your runs.** After a run, you open the app and talk about it. The app keeps the recording, transcribes it, and writes a clean log entry. Before saving, it asks for anything it didn't catch. Over time, it acts like a coach who remembers everything you've said.

**What it is not:** a run tracker. It has no start or stop run button, no GPS, no location, and no connections to Strava, Nike Run Club, watches or other apps. People keep using whatever they already run with, and they come to Runlog to log and reflect.

**Who it's for:** phone users only. Version 1 is a web app that people add to their home screen, so it opens like an app. Once version 1 feels right, it becomes a native Android app, then iPhone.

---

## Agreed features

### 1. Logging a run (the core)

**Record**
- A big mic button opens a full-screen recorder with a timer and a moving waveform.
- Pause, resume, stop and save, or discard.
- Prompt chips help when you go blank: *How far? How long? How did it feel? Any pain? Weather?*
- **Type instead:** a text box for when you can't talk, like on a train or at work. It goes through the same AI step.

**Write it up** (on the "Writing your log" screen, with visible steps)
1. Audio saved
2. Transcribed: speech to text
3. Writing your log: the AI pulls out the fields below
4. Coach is reading: the AI writes a short reply

**Fill the gaps** (always happens before saving)
- The app shows every value it found, each labelled with where it came from: **You said** or **You entered**.
- **Distance and time are always logged.** If either is missing, the app asks for it ("I didn't catch your distance. How far did you go?"). You can answer with:
  - steppers and quick picks (3 km, 5 km, 10 km, "Same as last run"), or
  - your voice ("about 5K, half an hour").
- **Pace is always logged** and is worked out from distance and time. It's never asked for or guessed.
- **Effort** (1 to 10) and **feeling** (great, good, okay, rough, awful) are one-tap questions if not mentioned. They can be skipped.
- If a number was vague ("about 5K, I think"), the app asks you to confirm it before saving.
- An **"I didn't track it"** option stays available, so a run is never stuck unsaved. Runs saved that way are marked as incomplete.

**What a log contains**

| Field | Source | Required |
|---|---|---|
| Date and time | Automatic | Yes |
| Voice recording | Recorder | Yes, unless typed |
| Raw transcript | Speech to text | Yes |
| Title, for example "Easy 5K by the river" | AI | Yes |
| Summary, 2 to 4 sentences | AI | Yes |
| Distance (km or mi) | You said or you entered | Yes, asked if missing |
| Time (duration) | You said or you entered | Yes, asked if missing |
| Pace | Worked out | Yes, automatic |
| Effort, 1 to 10 | You said or one tap | Optional |
| Feeling | You said or one tap | Optional |
| Aches and pains | Only if you mention them | Optional |
| Weather | Only if you mention it | Optional |
| Place or route name | Only if you mention it | Optional |
| Tags, like easy, long run, intervals, hills | AI | Automatic |
| Coach reply | AI | Automatic |

**The AI's main rule:** it **never makes up a number**. Any figure in a log was said or entered by you, or worked out from what you said or entered.

**Run detail screen**
- Title, date, big distance, plus pace, time and effort.
- Audio player with a waveform.
- **Summary** and **Transcript** tabs.
- Chips for feeling, tags and aches.
- The coach's reply.
- Edit any field, share, or delete.

### 2. Your log (home)
- A big total for the week, month, year or all time, with runs, average pace and total time.
- **Weekly streak.** It counts weeks where you met your runs-per-week goal, not days, so rest days don't break it.
- A coach note card with a pattern the AI spotted ("third time this month you've mentioned your left calf").
- A list of recent runs, plus search and filter by tag.
- A tab bar: Log, Insights, **Record** (in the centre), Ask, You.

### 3. Coming back (engagement)
- **Coach reply after every run:** short, specific, and based on what you said, your goals and your history.
- **On this day:** "1 year ago today…" with your old voice note to play.
- **Weekly recap:** written by the AI every week.
- **Quote cards:** turn a line from your rant into a shareable image for Instagram Stories, with the distance and date.
- **Ask your log:** a chat about your own history ("When did my knee last hurt?", "Am I getting faster?").
- **Achievements:** badges such as First 10K, Rain runner, Early bird, or "Said 'never again' 5 times".
- **Insights:** a weekly distance chart, a mood trend, and an aches body map.
- **Year in review ("Wrapped"):** your most-said word, your toughest run, your best quote. Later version.
- **Reminder after your usual run time:** "How'd it go? Tap to talk." Later version.

### 4. Accounts
- **Welcome** screen: "TALK. RUN. LOG." with Create account and Log in.
- **Sign up:** Continue with Google, or name, email and password.
- **Log in**, plus forgot password.

### 5. Onboarding (after sign-up)
Five steps with a progress bar. Everything after your name can be skipped and filled in later.
1. **About you:** profile photo, username, date of birth (gives your age), sex (optional).
2. **Body:** height and weight, with cm/ft and kg/lb switches.
3. **Health:** condition chips (asthma, heart condition, high blood pressure, diabetes, knee or back problems, pregnant, recent injury, other), a free-text note, and a switch for whether the coach may use it.
4. **Goals:** train for a race (with a date), lose weight (start and target), get faster, run consistently, or "just for my head". Plus runs per week.
5. **Last bits:** experience level, units (km or miles), and an optional bio.

### 6. Profile
- **Public part:** accent-coloured header, photo, name, @username, bio, totals (distance, voice logs, streak), goal progress bars, personal bests, and badges.
- **Body and health** (private): age, height, weight and health notes. Privacy switches for "coach can use health notes" and "show weight goal on profile", plus **Delete health data**.
- **Appearance:** dark or light, and 6 accent colours (Volt, Ember, Electric, Flamingo, Violet, Mint). The setting is remembered.

### Not in scope
- GPS, location, and start or stop run.
- Cadence and heart rate.
- Strava, Nike Run Club, Health Connect, watches and other devices.
- Social features: friends, clubs, feeds.

### Ideas for later

**Pre-run check-in (first thing after version 1)**
- Before heading out, tap **"About to run"** to open a log session.
- Optionally record a quick intention ("easy 5K, legs feel heavy").
- The app saves your **location once**, at that moment, if you allow it. That gives the log a place name and the weather automatically.
- After the run, you continue the same session with your rant. The log then has both the before and after: "You set out for an easy 5K and ended up pushing the pace."
- **Tracking the whole route** only works properly in the native app. A web app loses GPS when the screen locks. So route tracking waits for the native version, and only if it still fits a journal app.
- Upload a screenshot of a run summary from any app, and let the AI read the distance, time and pace from it.
- Weather from the city in your profile, which still needs no location permission.
- Highlighting each word in the transcript as the audio plays.
- Social features: running buddies, voice-note replies, group challenges.

---

## How version 1 is delivered: a phone-only web app

- It's a **Progressive Web App (PWA):** a website people install from their phone browser.
  - On **Android:** Chrome shows an *Install app* prompt, or you use menu → *Add to Home screen*.
  - On **iPhone:** Safari → Share → *Add to Home Screen*.
- Once installed, it opens full screen from its own home-screen icon, with no browser bar.
- **Phone only:** on a laptop, the site shows "Runlog is made for your phone" with a QR code to open it there.
- Recording the mic works in both Chrome on Android and Safari on iPhone.
- This version exists to **test the features and the feel**. The native app comes after, and it reuses the same backend.

## Tech stack (all free tiers to start)

| Part | Choice | Notes |
|---|---|---|
| App | **Next.js + TypeScript** | React, which you know. Its server routes keep API keys secret. |
| Styling | **Tailwind CSS** | Theme colours set up as variables for dark/light mode and the accents. |
| Installable app | Web app manifest + service worker | Home-screen icon, full screen. |
| Accounts | **Supabase Auth** | Google sign-in plus email and password. |
| Database | **Supabase Postgres** | Users, profiles, runs, achievements. Row Level Security keeps each person's data private to them. |
| Audio and photos | **Supabase Storage** | Voice notes and profile photos. |
| Speech to text | **Groq Whisper** (`whisper-large-v3-turbo`) | Free tier, about 8 hours of audio a day. |
| Writing the log, coach replies, recaps, Ask | **Google Gemini Flash** (free tier) | Returns structured JSON for log fields. |
| Hosting | **Vercel** (free) | One push to deploy. Gives you a real URL to test on your phone. |

- All AI calls go through one file, `lib/ai.ts`. When a free tier changes, you change one file.
- **Free-tier catches:**
  - Supabase pauses free projects that are unused for about a week; one click wakes them up.
  - Gemini's free tier may use prompts to improve Google's products, so say so in the privacy policy.
  - Limits change, so check them when you sign up.

## Data model (first draft)

```ts
profiles      { id, name, username, photo_url, bio, birth_date, sex,
                height_cm, units, experience, theme, accent, created_at }
health        { user_id, weight_kg, conditions[], notes,
                coach_can_use, show_weight_goal }   // private, separate table
goals         { id, user_id, type, target_value, target_date, runs_per_week, active }
runs          { id, user_id, recorded_at, audio_url, audio_seconds, input: "voice" | "text",
                raw_transcript, title, summary,
                distance_km, duration_sec, pace_sec_per_km,
                effort, feeling, aches[], weather, place, tags[],
                field_sources jsonb,                  // { distance: "said" | "entered", ... }
                coach_reply, is_complete, status }
achievements  { user_id, badge_key, earned_at }
```

## Build phases

| Phase | What gets built | You can… |
|---|---|---|
| **0. Setup** | Next.js, Tailwind, theme system, phone-only layout, deploy to Vercel | open it on your phone |
| **1. Accounts** | Supabase, welcome, sign up, log in, Google sign-in | create an account |
| **2. Onboarding and profile** | The 5 steps, profile page, body and health, appearance | fill in and edit your profile |
| **3. Record** | Recorder, pause and stop, type instead, upload audio | record and play back a rant |
| **4. AI log** | Transcribe → write log → **fill the gaps** → save | log a real run end to end |
| **5. Log and detail** | Home totals, run list, run detail, edit, delete | browse your history |
| **6. Coach** | Coach reply per run, coach note on home | get replies |
| **7. Engagement** | Streak, On this day, weekly recap, quote cards, achievements | feel hooked |
| **8. Insights and Ask** | Charts, mood, aches map, Ask your log | ask your history questions |
| **9. Install polish** | Icon, splash screen, install prompt, QR code on desktop | add it to your home screen |
| **Later** | Wrapped, reminders, screenshot import, then the **native Expo app** | — |

Phases 0 to 5 make a usable first version. Everything after that adds to it.

## What you'll need
- Node.js 20 or newer, VS Code, Git, and a GitHub account (for Vercel).
- Free accounts and keys:
  - **Supabase:** project URL and keys.
  - **Groq:** API key.
  - **Google AI Studio:** Gemini API key.
- Keys live in `.env.local`, never in the code and never sent to the phone.

## Technical design and backend

The full technical design is in **[TDD.md](TDD.md)**. It's written to be imported into Notion (Import → Markdown). It covers:

- **Backend basics in plain language:** frontend vs backend, requests and status codes, API routes, tables and SQL, auth and sessions, Row Level Security, secrets, and storage.
- **Architecture:** how the phone, Supabase (database, storage, auth), the Next.js API routes on Vercel, Groq and Gemini fit together, with diagrams.
- **Routing:** every URL, its screen in the mockups, its layout group, and the middleware rules (logged out → welcome; not onboarded → onboarding).
- **Every page in detail:** what it shows, where its data comes from, its actions, and its empty and error states.
- **Database:** all 9 tables with their columns, the security rules for each, the storage buckets, and the queries for totals, streaks, On this day and personal bests.
- **API:** 10 endpoints with inputs and outputs, shared rules, errors and retries, and limits.
- **AI pipeline:** transcription, extraction (with the "never make up a number" rules and a JSON schema), coach replies, Ask your log, weekly recaps, and badge rules.
- **A backend walkthrough:** 14 lessons, each marked as yours to build, done together, or handed to Claude, with checkpoints and common mistakes. Reference SQL and code are included to check your work.
- **Security and privacy, testing, environment variables, deployment and free-tier limits.**

**In short, the backend is:**
- **Supabase** for accounts (email and Google), the Postgres database, and file storage. Row Level Security means each user can only ever see their own data.
- **Next.js API routes on Vercel** for anything that needs secret keys or rules: transcribing, writing the log, filling gaps and saving, coach replies, Ask, recaps, badges and account deletion.
- **Simple reads and edits** (your runs, profile, goals, settings) go straight from the phone to Supabase, protected by those same security rules.

The build phases above line up with the walkthrough: phases 1 and 2 are lessons 1 to 7; phases 3 and 4 are lessons 8 to 10; phases 6 to 8 are lessons 11 and 12; lesson 13 is hardening before anyone else uses it.

## Design reference
- [design/mockup.html](design/mockup.html): log, record, writing, run detail, insights, ask, share and profile screens.
- [design/mockup-account.html](design/mockup-account.html): welcome, sign up, log in, onboarding, profile, body and health, and fill the gaps.

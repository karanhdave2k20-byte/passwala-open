# Passwala web apps

The two phone apps as websites. Same pages, same servers, same database.

- Window 760 px or wider (computer): a website. Passwala has a menu on top, card
  grids and a footer; Passwala Business has a menu on the left.
- Narrower (phone): exactly the phone app.

The website layout is in `widgets/site.dart` and `widgets/web_frame.dart`. Screens
ask `isSite(context)` where the two differ.

| Folder | What | Port |
| --- | --- | --- |
| `passwala-main` | Passwala (customers) | 5050 |
| `vendor` | Passwala Business | 5070 |

Each folder has the app (`lib`, `assets`, `web`) and its own copy of the server
(`backend`). The server sends the website from `backend/public` and answers the
API on the same address.

## Build

Needs Flutter and Node 20 or newer. Run it again after every change in `lib`.

```
node build.mjs                  both
node build.mjs passwala-main    only one
```

## Try it on this PC

Run `npm install` in both `backend` folders and build once, then:

```
node run.mjs
```

Starts both sites with a test database and test listings. Every login code is 123456
and no real money moves. Data stays in `.local`; delete that folder to start fresh.

## Run with real settings

```
cd passwala-main/backend
npm install
npm start
```

Then open http://localhost:5050 (the business app: http://localhost:5070).
The settings go in `backend/.env`; `.env.example` lists them.

## Put online

One Node web service per folder: root `webapp/<app>/backend`, build
`npm ci --omit=dev`, start `npm start`. `backend/public` must be there too, so
build first.

- Use the same settings as the phone app's server, above all `DATABASE_URL` and,
  for `vendor`, `BANK_DATA_KEY`. With another key the saved bank details cannot be read.
- Do not set `RUN_TIMERS`. The phone apps' servers already do the timed jobs
  (automatic approval, erasing deleted accounts) on the same database.
- The site must be on https. Browsers allow location, camera and alerts only there.

## Different from the phone app

- Alerts come only while the site is open in a tab.
- No fingerprint app lock.
- No Google login yet.
- One login at a time: logging in on the web logs the phone app out.

## Copies

`lib` and `backend` are copies. A change in the phone app or its server has to be
made here too.

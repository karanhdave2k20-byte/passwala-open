<div align="center">

# Passwala

**Local shops, services, events and rides in one app**

[![License: MIT](https://img.shields.io/badge/License-MIT-0A7480.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-apps-0A7480)
![Node.js](https://img.shields.io/badge/Node.js-servers-0A7480)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-database-0A7480)

</div>

Passwala is made for Indian cities. Customers book and pay, businesses manage their work, and an admin panel keeps both sides running. The apps are in English, Hindi and Gujarati.

## Customer app

<p align="center">
  <img src="docs/images/customer-home.png" width="23%" alt="Home page with events nearby">
  <img src="docs/images/customer-explore.png" width="23%" alt="Explore page">
  <img src="docs/images/customer-events.png" width="23%" alt="Events page">
  <img src="docs/images/customer-event.png" width="23%" alt="One event with its tickets">
</p>

- Order from nearby shops, book services, buy event tickets and book a bike, auto or car ride
- Pay by UPI, use coupons and split a ticket bill with friends
- Dark mode, and colours that change on festival days

## Business app

<p align="center">
  <img src="docs/images/business-home.png" width="23%" alt="Shop home page">
  <img src="docs/images/business-services.png" width="23%" alt="Service provider home page">
  <img src="docs/images/business-create-event.png" width="23%" alt="Creating an event">
</p>

- One app for shops, service providers, event organisers and riders
- Orders, bookings, stock, and QR ticket scanning at the gate

## Admin panel

<p align="center">
  <img src="docs/images/admin-pay-vendors.png" width="92%" alt="Admin page showing what each business is owed">
</p>

- Approve businesses, check payments, make coupons, answer support requests
- See every booking behind the money each business is owed

## What is in this repository

| Folder | What it is | Built with |
|---|---|---|
| `passwala/` | Customer app | Flutter |
| `vendor/` | Business app for shops, services, event organisers and riders | Flutter |
| `passwala/backend/` | Customer API | Node.js, Express |
| `vendor/backend/` | Business API | Node.js, Express |
| `webapp/` | Both apps as websites, each with its own server | Flutter web, Node.js |
| `admin/backend/` | Admin panel and its API | Node.js, Express, plain JavaScript |
| `database/` | PostgreSQL schema shared by all three servers | SQL |

## Run it on your computer

You need Flutter (Dart 3.11 or newer), Node.js 20.9 or newer and PostgreSQL 14 or newer.

**1. Database.** Create an empty database and run these files in this order:

```
database/main_database.sql
database/vendor_database.sql
database/admin_database.sql
```

**2. Servers.** In each of the three `backend` folders, copy `.env.example` to `.env`, fill in your own values, then:

```
npm install
npm run dev
```

With `WHATSAPP_PROVIDER=mock` and `NODE_ENV=development` no real messages are sent. Before you go online, set up a real provider, and add your phone number under Settings in the admin panel so that admin logins need a code.

The customer API runs on port 5050, the business API on 5060 and the admin panel on 5070.

**3. Apps.** Give the address of your own server (your computer's address on the Wi-Fi):

```
cd passwala
flutter run --dart-define=API_BASE_URL=http://192.168.1.5:5050

cd vendor
flutter run --dart-define=VENDOR_API_URL=http://192.168.1.5:5060/api/vendor
```

Release builds always use the address in `productionBaseUrl`. Change it to your own server in `passwala/lib/constants/app_constants.dart` and `vendor/lib/core/api/vendor_api.dart` before you build one.

## Tests

`npm test` in a backend folder starts its own test database. `flutter test` runs the app tests. Five customer app tests also need a test server; see `passwala/backend/test/e2e.mjs` (`SERVE=1`).

## Get involved

Issues and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first, also for how to report a security problem.

## License

The code is under the [MIT License](LICENSE). The fonts have their own licence (see `OFL.txt` beside them). The Passwala name, logo and app icon are not part of the MIT License: please use your own if you publish your own version.

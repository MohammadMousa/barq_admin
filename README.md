# barq_admin

The Barq administration dashboard (Flutter web). Part of [Barq](https://github.com/MohammadMousa/barq), a ride-hailing
and parcel delivery marketplace where drivers compete on price.

[![Watch the Barq demo: customer app, driver app and this dashboard](https://img.youtube.com/vi/KdCxQNa-VtM/maxresdefault.jpg)](https://youtu.be/KdCxQNa-VtM)

Demo video of the whole platform (narrated by on-screen text in Arabic, about 2 minutes).

![Overview](docs/screenshots/01_overview.png)

| Insights | Payments |
|---|---|
| ![Insights](docs/screenshots/featured/02_insights.png) | ![Payments](docs/screenshots/featured/03_payments.png) |

| Driver review | Settings |
|---|---|
| ![Driver review](docs/screenshots/featured/04_driver_review.png) | ![Settings](docs/screenshots/07_settings.png) |

Screenshots use fictional people and phone numbers.

## Features

- **Overview:** what is happening now (active trips, open requests, drivers online, drivers waiting for review), then
  gross volume per day as a smooth area line beside a performance list (commission, average fare, completed and
  cancelled trips, acceptance and cancellation rates, drivers), a heatmap of busy hours by weekday, completed trips per
  day as thin bars with a 7-day average, commission per week, how customers pay (donut with the total) and the top
  drivers. One date range, the last 30 days at first, drives the whole page.
- **Insights:** trips by hour and by weekday, average fare per day, requests against cancellations, and why requests
  ended without a trip. It uses the same date range.
- **Drivers:** review each driver's documents (view, approve or reject with a reason; the driver is notified), then
  approve, reject, suspend or ask for more information.
- **Customers, trips and requests:** search drivers and customers, suspend or reactivate accounts, see trips with a map
  and the open requests with their offers, and hide or restore a rating.
- **Payments:** every online payment with its method and card brand (Visa, Mastercard, mada, Apple Pay), a coloured
  status, a Refund action, and a way to settle a refund the provider did not confirm.
- **Finance:** cash collected, commission, online payments, driver balances and transactions; record settlements,
  payouts and corrections from a driver's page.
- **Settings and audit log:** country, fares, commission, cancellation, payment methods, vehicle types, parcel
  categories, driver documents and languages, grouped and shown in readable units. The
  audit log says who did what in words, with names instead of ids.
- **English and Arabic:** switch at any time without losing the page; the layout mirrors for right to left, and amounts
  and dates stay readable. Readex Pro (titles and numbers) and IBM Plex Sans Arabic (text) are bundled, so Arabic and Latin text look the same everywhere.
- **Light and dark theme:** a toggle in the top bar, remembered between visits.
- Lists keep showing their current rows while a filter reloads.

## Run

Needs Flutter, Docker, the [`barq`](https://github.com/MohammadMousa/barq) backend running, and
[`barq_shared`](https://github.com/MohammadMousa/barq_shared) checked out next to this folder.

```bash
scripts/deploy.sh          # http://localhost:5001
```

The server address is read from `web/config.json` when the page loads. The backend allows the origin
`http://localhost:5001`; set `BARQ_CORS_ORIGINS` there for any other.

Sign in with the administrator set in `barq/.env` (`BARQ_BOOTSTRAP_ADMIN_USERNAME` / `_PASSWORD`).

## Test

```bash
flutter analyze
```

Related: [barq](https://github.com/MohammadMousa/barq) (backend and docs),
[barq_shared](https://github.com/MohammadMousa/barq_shared),
[barq_customer](https://github.com/MohammadMousa/barq_customer),
[barq_driver](https://github.com/MohammadMousa/barq_driver).

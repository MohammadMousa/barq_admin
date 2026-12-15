# barq_admin

The Barq administration dashboard (Flutter web). Part of [Barq](https://github.com/MohammadMousa/barq), a ride-hailing
and parcel delivery marketplace where drivers compete on price.

![Overview](docs/screenshots/01_overview.png)

| Trips | Finance |
|---|---|
| ![Trips](docs/screenshots/04_trips.png) | ![Finance](docs/screenshots/05_finance.png) |

| Drivers | Settings |
|---|---|
| ![Drivers](docs/screenshots/02_drivers.png) | ![Settings](docs/screenshots/07_settings.png) |

Screenshots use fictional people and phone numbers, with a mix of English and Arabic names.

## Features

- Overview: KPIs, daily completed trips and volume.
- Drivers (document review, approval), customers, trips with map, open requests.
- Finance: cash collected, commission, driver balances, payouts and corrections; payments and refunds.
- Settings (fares, commission, cancellation, languages) and an audit log. English and Arabic (right to left).

## Run

Needs the [`barq`](https://github.com/MohammadMousa/barq) backend (Docker).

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
[barq_customer](https://github.com/MohammadMousa/barq_customer),
[barq_driver](https://github.com/MohammadMousa/barq_driver).

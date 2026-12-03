# MobiBiz

MobiBiz is a Flutter mobile app for ERPNext. It connects to a Frappe/ERPNext site and gives field and office users mobile access to sales, purchase, stock, support, POS, healthcare and employee self service (ESS) workflows, including offline item and customer search.

**Current version:** 1.10.0 (build 140)

## Features

### Core app

- **Login** with a username, email ID or phone number, a password and the ERP site domain.
- **Home screen** with a welcome app bar, frequently used modules, parent group navigation in the footer, global search, notifications and a profile icon.
- **Profile drawer** with Profile, Privacy and policies, Settings, Logout and a company switcher for users with access to more than one company.
- **Settings** for the printer, default warehouse, Auto Submit Pick List, Filter Customers by Sales Person, Show Stock Quantity in Item Search, Location Tracking, Sync Data and Reset Cached Data.
- **Offline sync** of items and customers into a local SQLite database (sqflite), so item and customer searches in every module are fast.

### Parent groups and modules

| Group | Modules |
|---|---|
| Sales | Estimate, Customers, Sales Orders, Sales Invoice, Sales Manager, Sales Quotation, Sales Return, Material Demand |
| ESS | Checkin, Projects, Attendance, ToDos, Tasks |
| Purchase | Purchase Receipt, Purchase Request, Supplier Pricing |
| Stock | Products, Pick, Stock, Pick List |
| Support | Maintenance Visit |
| POS | Material Request, Stock Updates, POS Invoice |
| Healthcare | Patient Appointment |

Highlights:

- Create, update and submit Estimates, Sales Orders and Sales Quotations; save Sales Invoices as drafts; download documents as PDF and share estimates through WhatsApp.
- Variant matrix entry on Sales Orders for template items (items with variants).
- Sales Manager dashboard with visit log (odometer, site visits, expenses and EEM submission), executive report and performance report.
- Purchase receipts created from purchase orders, with scanner support for serial and batch numbers.
- Warehouse picking with manual and scan modes, and pick lists assigned to pickers.
- Employee self service: checkin with location, attendance calendar, projects, tasks (list, Gantt and calendar views) and ToDos.
- POS invoicing and stock entries.

For the full, module-by-module feature list, see the MobiBiz Feature List Documentation.

## Tech stack

- **Framework:** Flutter (Dart), Android
- **State management:** `provider` (`ChangeNotifier`)
- **Networking:** `dio`
- **Local storage:** `sqflite`, `shared_preferences`
- **Other packages:** `connectivity_plus`, `intl`, `open_filex`, `path_provider`, `share_plus`, `syncfusion_flutter_pdfviewer`, `flutter_map`, `geolocator`, `mobile_scanner`, `image_picker`, `package_info_plus`, `flutter_bluetooth_printer`
- **Backend:** Frappe/ERPNext

## Architecture

The app follows a three-layer structure:

| Layer | Responsibility |
|---|---|
| API services (`apiservices.dart`) | Dio HTTP calls that return raw data |
| Providers (`provider.dart`) | Business logic and state, using `ChangeNotifier` |
| UI screens | Navigation and rendering |

Shared builders and helpers live under `lib/utils/`.

## Backend requirements

MobiBiz talks to a Frappe/ERPNext site and relies on these custom Frappe apps being installed on it:

- `tqerp_bd`
- `tqerp_mobibiz_serv`
- `tq_crm_support`
- `tqerp_mobibiz_admin`

The app uses standard Frappe endpoints (for example `frappe.desk.search.search_link`, `frappe.desk.reportview.get`, `frappe.client.get_count` and `frappe.client.submit`) together with the custom whitelisted methods from the apps above.

## Getting started

### Prerequisites

- Flutter SDK
- Android Studio with the Android SDK
- Java 17

### Run the app

```bash
git clone <repository-url>
cd <project-folder>
flutter pub get
flutter run
```

On first launch, sign in with your credentials and the domain of your ERP site (for example `yoursite.frappe.cloud`).

### Build for release

```bash
flutter build appbundle --release
```

Release signing must be configured before building. The Android build uses Gradle 8.14, Android Gradle Plugin 8.11.1, Kotlin 2.2.20 and Java 17, with core library desugaring enabled (`desugar_jdk_libs:2.1.4`).

## Contributing

1. Create a branch for your change.
2. Follow the three-layer structure: API method, then provider method, then UI.
3. Run `flutter analyze` before opening a pull request.
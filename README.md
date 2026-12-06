# 🥛 Milk Distribution Management App

A Flutter application designed to simplify milk distribution, customer management, daily delivery tracking, and monthly billing on Android, Windows, and the web.

## 📌 About the Project

This application was developed to solve a real-world problem in a local milk distribution business.

Previously, customer details, daily milk quantities, and monthly billing calculations were maintained manually in notebooks. This application aims to digitize that process by providing a centralized system for managing customers, recording daily deliveries, and calculating monthly bills.

## ✨ Features

- **Customer Management:** Add and manage customer information.
- **Daily Milk Tracking:** Record daily milk quantities for individual customers.
- **Multiple Delivery Shifts:** Support for customers receiving milk in one or two shifts.
- **Flexible Billing Cycles:** Configure individual billing start and end dates.
- **Customer-Specific Pricing:** Maintain different milk rates for different customers.
- **Monthly Billing:** Calculate total milk consumption and payment amounts.
- **Customer Search:** Search for customers using their name or phone number.
- **Local Data Storage:** Store application data using SQLite.

## 🛠️ Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Mobile app development |
| Dart | Programming language |
| SQLite | Local database |
| Android, Windows, Flutter Web | Target platforms |
| Git & GitHub | Version control |

## 🌐 Web

The web app stores its SQLite database in the browser's IndexedDB. A fresh web
database is populated with editable sample customers and recent delivery
entries. Google sign-in and Google Drive backup are not available in the web
demo; Android and desktop retain their existing behavior.

Run the following from the project root after installing Flutter:

```bash
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter run -d chrome
```

The setup command creates `web/sqlite3.wasm` and `web/sqflite_sw.js`, which
must be present alongside `web/index.html` when building or deploying:

```bash
flutter build web
```

For Vercel, configure `build/web` as the static site output directory.

## 📱 Screenshots

Screenshots of the application will be added here.

### Customer Management
<!-- Add screenshot here -->

### Customer Details
<!-- Add screenshot here -->

### Daily Milk Entry
<!-- Add screenshot here -->

### Monthly Billing
<!-- Add screenshot here -->

## 📂 Project Structure

```text
milk_app/
├── lib/
│   ├── main.dart
│   ├── database.dart
│   └── billing.dart
│
├── test/
│   ├── widget_test.dart
│   └── billing_test.dart
│
├── android/
├── ios/
├── web/
├── windows/
├── linux/
├── macos/
│
├── pubspec.yaml
└── README.md
```

## ⚙️ Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or VS Code
- Android emulator or physical Android device

### Installation

**1. Clone the repository**

```bash
git clone https://github.com/mayank37739/Milk-App.git
```

**2. Navigate to the project directory**

```bash
cd Milk-App
```

**3. Install dependencies**

```bash
flutter pub get
```

**4. Run the application**

```bash
flutter run
```

## 🎯 Project Objective

The objective of this project is to demonstrate how mobile application development can solve real-world business problems by replacing manual record-keeping with a digital management system.

## 👨‍💻 Developer

**Mayank Kumar**

GitHub: [mayank37739](https://github.com/mayank37739)

Project: [Milk Distribution Management App](https://github.com/mayank37739/Milk-App)
# MONTRA

**Your money. Your perspective.**

MONTRA is an iOS-first personal finance app built with Flutter and designed around local-first privacy.

## Product direction

- iPhone-first development, with Android and Windows targets planned from the same Flutter codebase.
- Manually recorded income and expenses, assigned to individual accounts, with editable transaction details.
- Multiple cash, bank, card, savings and other accounts.
- Account-to-account transfers that do not inflate income or spending totals.
- Custom monthly category budgets with live spending progress.
- Searchable activity history with All, Income and Expenses filters.\n- Weekly spending chart calculated from actual transactions.
- Recurring income and expenses with automatic catch-up when the app opens.
- JSON backup export and restore.
- Dark and light appearance, with TND as the default display currency. Changing this setting changes the displayed currency label only; no foreign-exchange conversion is performed.
- No account registration, bank connection, analytics service or cloud synchronization.

## Current implementation status

The current development branch adds the local finance data model, account balances, transfers, custom budgets, recurring schedules and versioned JSON backup/restore. The interface includes account, budget and recurring screens.

This is active development, not a release build. The next verification step is to run Flutter analysis, unit tests and the iOS build in GitHub Actions. No iOS signing or App Store distribution is configured yet.

## Data and privacy

MONTRA stores records locally in the app's private preferences store and does not send transaction data to a server. MONTRA does not add a separate encryption layer to local records. JSON backup files contain readable financial information and are **not encrypted**; store them somewhere private and protect the device with a passcode. Restoring a backup replaces the current local dataset.

The app does not connect to banks, fetch balances automatically or provide financial advice. All records are entered or reviewed by the user.

## Development

Install the current stable Flutter SDK, then run:

```sh
flutter create --platforms=ios,android,windows --project-name montra --org com.hatemdardour .
flutter pub get
flutter analyze
flutter test
flutter run
```

The iOS build requires macOS and Xcode. Windows builds require the Windows desktop toolchain and Visual Studio C++ workload.

## License

No open-source license has been selected. All rights are reserved by the project owner unless a license is added.

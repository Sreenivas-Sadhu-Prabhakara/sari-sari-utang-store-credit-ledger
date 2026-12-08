# Sari-Sari Utang (Store-Credit) Ledger

A Flutter app for sari-sari stores: the utang listahan kept on the phone, with a credit limit per
customer, receivables aging, GCash collect-request reminders you send yourself, and a
**safe to extend?** answer at the counter.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) — open-source software
for micro and small businesses in India and the Philippines.
Explainer: <https://sreenivas-sadhu-prabhakara.github.io/sari-sari-utang-store-credit-ledger/>

## What it does

A page per customer with two kinds of line — **utang** (goods taken on credit) and **bayad** (money
received) — each carrying its own date, so an old notebook line entered today keeps its real age.
On top of that book it works out the four things a notebook cannot:

- **Safe to extend?** Type the amount being asked for and the answer is **YES**, **CAREFUL** or
  **NO**, with every reason in pesos and days. It is advice, never a lock: you can save the line
  anyway.
- **Credit limits.** One limit per customer, or one store-wide limit for everyone. Shows the room
  left and flags *near limit* / *at limit* / *over limit*.
- **Receivables aging.** A bayad settles the **oldest utang first**; what stays open is aged into
  0–7, 8–15, 16–30, 31–60 and 61+ day buckets, per customer and for the whole store, with the
  overdue and past-stop totals and the amount written off as bad debt.
- **Collect-request reminders.** A message in Tagalog, English or Cebuano naming the balance, the
  date of the oldest unpaid item and your own GCash number and account name — which **you** send
  from your own Messenger, Viber or SMS. The app sends nothing and never contacts GCash.

Every amount is a whole number of centavos from the keypad to the CSV export. No floating-point
money anywhere, so a long listahan adds up to the centavo, and `standing.balance` always equals the
plain sum of the lines (there is a test for exactly that).

## Who it's for

Owners of sari-sari stores and neighbourhood tindahan who already sell on utang and already keep a
notebook — and who have noticed that the notebook never says no. Built for a cheap phone, one hand
and a queue at the counter: large numbers, no sign-up, no tutorial, works in aeroplane mode.

## The named rules it implements

| Rule | Where it comes from | What the app does |
|---|---|---|
| Customer names, mobile numbers and debts are personal information | **Data Privacy Act of 2012** (Republic Act No. 10173) | Keeps the book on the one phone and sends it nowhere. A customer's page can be shown or shared with them (*Share statement*), corrected, or deleted — deleting a customer erases their lines too. *Delete all data on this phone* wipes everything. |
| Reminders go to the debtor, privately | Same Act | One message to one customer, handed to the owner to send. Never a public list of who owes; never a request to someone who owes nothing or has paid ahead. |
| GCash is e-money from an issuer supervised by the **Bangko Sentral ng Pilipinas** | BSP supervision of e-money issuers | **Collection only, as text.** The reminder names your own GCash number and account name so the customer can check who they are paying. No GCash integration, no funds held, no money moved, no network call of any kind. |
| Credit limit, 15-day terms, 30-day stop line, 80% warning, 3-day reminder gap | **Your store** — none of these is a legal threshold | All five are editable fields in Settings, with those defaults. The verdicts and the aging follow your numbers. |
| Whether selling goods on store credit brings you under a lending or financing rule | *Check current rules* — it depends how you do it | The app charges no interest, calculates none and has no field for one. It records goods taken and money received. If you plan to charge interest or fees, ask the SEC or a lawyer first. |

## Install and run

Flutter 3.44 or newer (Dart SDK ^3.12.1).

```sh
git clone https://github.com/sreenivas-sadhu-prabhakara/sari-sari-utang-store-credit-ledger.git
cd sari-sari-utang-store-credit-ledger

flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # ledger, aging, verdict, reminder and UI rules
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build web --release # the same app in a browser
```

Android and web are set up in the repo; iOS is not — `flutter create --platforms=ios .` adds it,
and nothing in the app is Android-specific.

The app asks for no permissions. If the phone refuses it storage, the book still opens and still
adds up — it just cannot be kept, and the first screen says so rather than pretending the line is
safe.

### Layout

| Path | What is in it |
|---|---|
| `lib/domain/` | Pure Dart. Money in centavos, the book and its JSON format, oldest-first settlement and aging, the safe-to-extend rules, the reminder text, the CSV and statement export. No Flutter import — a test enforces that. |
| `lib/data/` | The book on the phone: one JSON document under one `shared_preferences` key, plus the store that decides when to save. |
| `lib/ui/` | Four tabs — Counter, Aging, Reminders, Settings — a page per customer, and the sheets that write a line. |
| `test/` | 114 tests: the arithmetic on fixtures, and the real widget tree over an in-memory book. |
| `docs/` | The GitHub Pages explainer. |

## Scope and accuracy — what it does **not** do

- **No cloud, no sync, no backup.** The book lives on one phone. It cannot be opened on a second
  phone, two people cannot keep it at once, and if the phone is lost, wiped or reset the book goes
  with it. The manual CSV export is the only backup and you have to remember to take it.
- **No connection to GCash** or any payment system. It cannot tell whether a customer has paid; you
  record the bayad when the money arrives. The collect request is text you send yourself.
- **Not a credit score.** The verdicts are your own policy applied consistently to the balance, the
  limit, the age of the oldest unpaid utang and whether you put the customer on hold. There is no
  model, no outside data and no prediction about the person.
- **Not an accounting package.** No interest, penalties, inventory, sales ledger, VAT, BIR forms or
  payroll.
- **The shipped thresholds are starting points**, not rules from anywhere. Set them to your own.
  Where this file says *check current rules*, do — regulations change, and this is a tool, not
  advice.

## License

MIT — see [LICENSE](LICENSE).

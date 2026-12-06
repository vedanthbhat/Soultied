# Soultied's server side

Two small Firebase Cloud Functions, in Mumbai (`asia-south1`), for **Soultied Plus**. There are two ways to pay, and both give the same kind of code:

- **In India: Razorpay**, in rupees (UPI, Indian cards, netbanking). The cheapest way to take Indian payments.
- **Anywhere else: Dodo Payments**, in the buyer's own currency. Dodo is the *merchant of record*: it sells Plus on Soultied's behalf and handles VAT, GST and sales tax around the world.

The functions:

- `plusOrder`: `GET` gives the prices (rupees from the settings below, and Dodo's from its products). `POST {plan: "month" | "year"}` makes a Razorpay order; `POST {plan, provider: "dodo"}` makes a Dodo checkout page that sends you back to soultied.app/plus/ with `?payment_id=…`.
- `plusCode`: asks Razorpay (`{orderId, paymentId, signature}`) or Dodo (`{provider: "dodo", paymentId}`) whether the payment went through. If it did, it makes a unique code once and puts it in Firestore under `plusCodes/{sha-256 of the code}`. The same payment always gets the same code back, so a closed tab can't lose it. Just the payment or order number from a receipt works too (that's "Lost your code?" on the page).

The page at **soultied.app/plus/** picks Razorpay or Dodo from where you are (you can switch), runs the checkout and shows the code. The browser extension checks a code against `plusCodes` before it turns cameras and voice on. The Firestore rules decide who can use a code: anyone who has it can add up to three browsers while it's valid, and nobody can list the codes.

`.github/workflows/firebase.yml` deploys these functions and `firestore.rules` whenever they change on `main`. With only one of Razorpay or Dodo set up, the other way to pay shows "opens soon" on the page.

## Switching payments on (once)

1. **Firebase on the Blaze plan.** Firebase console → soultied-c1543 → *Upgrade*. Cloud Functions and Secret Manager need it. At Soultied's size it costs about nothing; set a budget alert anyway.
2. **Razorpay (India).** Create the account and complete KYC (it checks soultied.app for the Terms, Privacy, Refunds and Contact pages). Then *Account & Settings → API Keys* → generate a key. Test-mode keys first if you like.
3. **Dodo Payments (everywhere else).** Sign up at dodopayments.com as an *Individual*, fill in the product form (describe Plus exactly as the Plus page does), do KYC (PAN) and add your bank. In the dashboard:
   - *Products → Create*: "Soultied Plus: 1 month" and "Soultied Plus: 1 year", each a **one-time** payment (not a subscription), priced in USD ($3.99 and $29.99). Copy each product id (`pdt_…`).
   - *Settings*: turn on *Adaptive currency*, so people abroad pay in their own currency.
   - *Developer → API Keys*: create a key.
   - Dodo has separate **test** and **live** modes, each with its own key and products. Start in test mode; when you go live, make the products again in live mode and swap the key and product ids.
4. **A deploy key for GitHub.**
   1. Google Cloud console → IAM & Admin → Service accounts (project soultied-c1543) → *Create service account* (e.g. `github-deploy`).
   2. Give it these roles: *Firebase Admin*, *Cloud Functions Admin*, *Cloud Run Admin*, *Service Account User*, *Secret Manager Admin*, *Service Usage Admin*, *Artifact Registry Administrator* and *Cloud Build Editor*.
   3. Open it → *Keys* → *Add key* → JSON. A file downloads. Keep it private.
5. **GitHub.** In vedanthbhat/Soultied → *Settings → Secrets and variables → Actions*:
   - **Secrets:** `FIREBASE_SERVICE_ACCOUNT` (the whole JSON file), `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `DODO_API_KEY`.
   - **Variables:** `DODO_MODE` (`test` or `live`), `DODO_PRODUCT_MONTH` and `DODO_PRODUCT_YEAR` (the `pdt_…` ids). Optional: `PLUS_MONTH_PAISE` (default `14900`, ₹149) and `PLUS_YEAR_PAISE` (default `119900`, ₹1,199).
6. Run *Actions → Deploy to Firebase → Run workflow* (it also runs on any change here). When it's green, soultied.app/plus/ takes payments.

## Plus in the iPhone app (App Store subscriptions)

Two more functions, with no keys of their own: `plusApple` (the app sends Apple's signed transaction after a purchase or renewal; the function checks Apple's signature, back to Apple Root CA - G3, and gives the place Plus until the period ends) and `appleNotify` (Apple's own messages about renewals and refunds). The logic is in `apple.js`. A subscription is remembered in `appleSubs/{original transaction id}` (only the server can read it), so one subscription can't be claimed by two accounts. The app locks nothing until the App Store's plans load, so nothing changes for testers before the products below exist.

Once, in App Store Connect (only the account holder can do the first two):

1. **Agreements, Tax, and Banking**: accept the **Paid Applications** agreement, and add the bank account and tax forms. Products don't load in the app until it's active.
2. *(Recommended)* Enrol in the **App Store Small Business Program**, so Apple keeps 15% instead of 30%.
3. **Soultied → Subscriptions**: create a subscription group "Soultied Plus" with two auto-renewable subscriptions:
   - `app.soultied.plus.year`, "Soultied Plus (yearly)", 1 year, $29.99 (India: ₹1,199)
   - `app.soultied.plus.month`, "Soultied Plus (monthly)", 1 month, $3.99 (India: ₹149)
   - For each: a display name and description ("Every movie night, every game and room, After dark's Hot cards and monthly stitches, for both of you"), a review screenshot (the `plus` shot on the native-shots branch), and an **introductory offer**: free trial, 1 week, new subscribers, all countries.
4. **Soultied → App Information → App Store Server Notifications**: Version 2, the same URL for Production and Sandbox: `https://asia-south1-soultied-c1543.cloudfunctions.net/appleNotify`
5. **App Privacy**: add **Purchases** (purchase history), linked to the user, used for App Functionality, not for tracking.
6. Send the subscriptions for review **with** the next app version (the first ones have to go together).

Testing: TestFlight purchases use the sandbox and cost nothing; a year renews every hour there. Check `appleSubs` and the place's `plus` in Firestore afterwards.

## Notifications on your person's iPhone

`pushNote` (in `push.js`, no keys of its own): when you seal today's letter, send a hug, make your move, put something on the TV, pin something up, leave a voice note, take today's photo or look after the pet, the iPhone app or soultied.app sends `{sid, kind, args}` with your Firebase sign-in. The function checks you're in that place, then decides from `spaces/{sid}/meta/push`:

- **their phones:** `devices[uid][key] = {token, tz, platform, at}`, kept by the iPhone app (Push.swift)
- **their switches:** `prefs[uid][group] = false` turns a group off (letters, touches, games, watch, wall, pet)
- **not at night:** nothing between 11pm and 8am in their time zone
- **not too often:** a gap per kind (and per game, per show), remembered in `sent`

The words are written here, not in the apps. Phones that have gone (the app deleted) are forgotten when Firebase says so. `joined` (your person just took the seat you saved them) has no switch: it happens once.

Once, for Apple's side: an APNs key (developer.apple.com → Keys, Apple Push Notifications service, Sandbox & Production) uploaded in Firebase → Project settings → Cloud Messaging → the `app.soultied.ios` app, in both the development and production slots.

## Your person's seat (invite nudges and totals)

`seatNudges` (in `seat.js`, no keys of its own) looks at every invite that's still open, once an hour: the GitHub Action `.github/workflows/seat-nudges.yml` asks for it (it does nothing if it ran in the last 20 minutes, so anyone asking more often changes nothing). For each place whose other seat is still empty it nudges whoever sent the invite, at most three times: about 2 hours after they first sent it (or made it, if they never did), a day after, two days after, each only between 10am and 9pm where their phone is, never after the invite runs out. Each says something different (the link might be buried, or "Rohan opened your invite"; make the room cozy meanwhile; the invite has N days left), and a tap opens the invite in the app.

What it reads: `spaces/{sid}/meta/seat` (the apps note when the invite was first sent and how: WhatsApp, the share sheet, copied) and `invites/{code}.openedAtMs` (the first time the link was opened; soultied.app and the app note it, and the rules let anyone with the code note just that, once). When your person takes the seat, their app tells you through `pushNote` (`joined`).

The totals, in Firestore at **`stats/seat`** (only the server can read it, so look in the Firebase console): `invited`, `shared` (and `via_whatsapp`, `via_share`, `via_copy`), `opened`, `joined`, `joinedAfterNudge`, `nudge1`–`nudge3`, `hoursToJoinTotal` (divide by `joined` for the average), and what the last run saw (`lastRun`).

It deploys with the other functions. Until then the hourly Action just notes that it isn't there yet.

## Testing it

- Razorpay test mode: pay with Razorpay's test cards or UPI `success@razorpay`.
- Dodo test mode: on the Plus page choose *Anywhere else* and pay with Dodo's test card from its docs.

Either way the page shows a real code and the extension accepts it. Codes made in test mode work like any other, so delete them in Firestore (`plusCodes`, `plusOrders`) before going live.

## Refunds

The policy is a full refund within 7 days (soultied.app/refunds). Refund in the Razorpay or Dodo dashboard, then delete that payment's code in Firestore: find its `plusOrders` record (the id is the Razorpay order id, or `dodo_` + the Dodo payment id) and delete the `plusCodes` document named by its `hash`.

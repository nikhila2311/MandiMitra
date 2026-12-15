# MandiMitra — Privacy

_Last updated: 15 December 2026 · App version 1.0.0_

MandiMitra helps farmers in Andhra Pradesh and Telangana decide where and when to sell red chilli, cotton, paddy, groundnut, tomato and onion. This page is the same text the app shows under **Settings → About & privacy**.

## What we store and why

- **Google sign-in:** your Google account's email and name, to sign you in.
- **Profile** (name, village, district, crops, language, costs): to compare mandis from your village.
- **My Sales:** your own record of sales and payments due.
- **Pooling trips and requests**, and the phone number you give for a trip: shown only to farmers on that trip.
- **Alert rules and notifications:** to send the alerts you set.
- **Device token:** to deliver notifications to this phone.
- **Mandi status reports and posts:** shown to others without your name.

Data is stored in a Supabase project (PostgreSQL). Row-level security means each farmer can read and change only their own rows; pooling phone numbers are visible only to accepted members of that trip.

## What we share

- We never sell your data and show no ads.
- Mandi reports and posts are anonymous.
- **Voice questions:** only the text of your question goes to Google Gemini to understand it — never the audio, your name, phone number or location. Prices and amounts in answers come from MandiMitra's own data.
- **Speech to text** is done by your phone's speech recogniser (Android / Google). MandiMitra itself never records or stores audio.
- **Road distances:** mandi and village coordinates go to OpenRouteService.
- **Push notifications** are delivered through Firebase Cloud Messaging (Google).

## Permissions

The app asks only when you use the feature that needs it, and explains why first:

| Permission | Used for |
|---|---|
| Location | Measuring the road distance from you to mandis. Other farmers never see it. |
| Notifications | The price, payment and pooling alerts you set. |
| Microphone | Asking a question by voice. |

## Delete my account

**Settings → Delete my account** permanently deletes your profile, sales, trips and requests, phone numbers, alert rules, notifications, device tokens, mandi reports and posts, and your sign-in account. Your open trips are cancelled first and the farmers on them are told. This cannot be undone. Copies on the phone are removed at the same time.

## Data sources

- Mandi prices: **Agmarknet via data.gov.in**, [Open Government Data License – India](https://data.gov.in/government-open-data-license-india).
- Map data: **© OpenStreetMap contributors** ([ODbL](https://www.openstreetmap.org/copyright)).
- Road distances: **OpenRouteService / HeiGIT**.
- Voice understanding: **Google Gemini**.

## Estimates only

Prices, costs, net amounts and forecasts are estimates to help you decide. Check at the mandi before you sell.

## Contact

Open an issue on the project's GitHub repository.

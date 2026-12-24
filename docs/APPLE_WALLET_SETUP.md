# Apple Wallet setup

Tilo can export a **Quick Cheat-Sheet** `.pkpass` for the active currency pair. The iOS app downloads that pass from `https://tilotravel.app/api/wallet-pass`. Signing stays off until the Pass Type ID certificate is configured on Vercel.

Until then the endpoint returns HTTP `501` with:

```json
{ "configured": false, "reason": "Apple Pass Type ID certificate not yet configured" }
```

The app then shows an in-app Wallet preview instead of `PKAddPassesViewController`.

## Vercel environment variables

Add these five variables to the Tilo landing-page Vercel project (Root Directory `landing-page/`). Use Production, Preview, and Development as needed.

| Variable | What to paste |
| --- | --- |
| `APPLE_PASS_TYPE_ID` | Pass Type ID, for example `pass.app.tilotravel.cheatsheet` |
| `APPLE_TEAM_ID` | Apple Developer Team ID |
| `APPLE_PASS_CERT_BASE64` | Base64 of the Pass Type ID `.p12` export, including the private key |
| `APPLE_PASS_CERT_PASSWORD` | Password used when exporting that `.p12` |
| `APPLE_WWDR_CERT_BASE64` | Base64 of Apple’s Worldwide Developer Relations certificate (`.cer` or PEM) |

Do not commit certificate files or these values to git.

## Apple Developer steps

1. In Certificates, Identifiers & Profiles, create a Pass Type ID such as `pass.app.tilotravel.cheatsheet`.
2. Create a Pass Type ID certificate for that identifier and install it on a Mac.
3. In Keychain Access, export the certificate **and** private key as a `.p12`.
4. Download the Apple WWDR intermediate certificate if it is not already in Keychain.
5. Base64-encode both files, for example:

```bash
base64 -i TiloPass.p12 | tr -d '\n'
base64 -i AppleWWDRCAG4.cer | tr -d '\n'
```

6. Add the five variables in Vercel, then redeploy the landing page.

## Check the endpoint

Unconfigured:

```bash
curl -i "https://tilotravel.app/api/wallet-pass?from=JPY&to=GBP&rate=0.0052"
```

Configured: the same URL should return `Content-Type: application/vnd.apple.pkpass`.

On a physical iPhone, **Save to Wallet** in Pocket notes then presents the system Add Pass sheet. Simulator builds keep the in-app preview because `PKAddPassesViewController.canAddPasses()` is false there.

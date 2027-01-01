# Installing DevDeck on iPad (Sideloading Guide — No Jailbreak Required)

DevDeck compiles an unsigned `.ipa` (`DevDeck-iOS-unsigned.ipa`) automatically in GitHub Actions so you can install it on your iPad using a **free Apple ID** — **no Mac required, no jailbreak required, and no \$99/year Apple Developer account required**.

Because DevDeck does not use paid iCloud/CloudKit entitlements, free-Apple-ID signing works out of the box.

---

## Step 1: Download `DevDeck-iOS-unsigned.ipa`

1. Open your **DevDeck** repository on GitHub in Safari on your iPad (or on a computer).
2. Go to **Actions** → **iOS Build** → click the latest successful run (or **Releases** if a version tag was published).
3. Download **`DevDeck-iOS-unsigned-ipa`** and unzip it to get **`DevDeck-iOS-unsigned.ipa`**.

---

## Step 2: Enable Developer Mode on Your iPad (One-Time)

iPadOS requires Developer Mode to run apps signed with your own Apple ID:

1. Open **Settings → Privacy & Security → Developer Mode** (this option appears automatically after your first sideload tool pairs with the iPad).
2. Toggle **Developer Mode** ON and restart your iPad when prompted.

---

## Step 3: Install the `.ipa` (Choose One Method)

### Option A: SideStore (Recommended — Wireless On-iPad Installs & Refreshes)

SideStore only needs a Windows/Linux/Mac computer **once** for initial setup. After that, you can install new DevDeck builds and refresh the 7-day signature directly on your iPad over Wi-Fi.

1. Follow the official SideStore setup guide at [sidestore.io](https://sidestore.io/) to install SideStore onto your iPad (one-time computer pairing).
2. On your iPad, download `DevDeck-iOS-unsigned.ipa` into the **Files** app.
3. Open **SideStore → My Apps → `+`** and pick `DevDeck-iOS-unsigned.ipa`.
4. Trust your Apple ID certificate if prompted in **Settings → General → VPN & Device Management**.
5. Tap **Refresh All** inside SideStore at least once every 7 days (or enable SideStore's iOS Shortcut automation to refresh automatically when charging on Wi-Fi).

### Option B: AltStore (Windows / Mac)

1. Install **AltServer** on your Windows PC or Mac from [altstore.io](https://altstore.io/).
2. Install AltStore onto your iPad via USB.
3. Open `DevDeck-iOS-unsigned.ipa` in **AltStore** on your iPad.
4. Keep AltServer running on the same Wi-Fi network to auto-refresh every 7 days.

### Option C: Sideloadly (Quickest One-Off USB Install)

1. Download **Sideloadly** on Windows or Mac from [sideloadly.io](https://sideloadly.io/).
2. Plug your iPad into your computer via USB.
3. Drag `DevDeck-iOS-unsigned.ipa` into Sideloadly, enter your Apple ID, and click **Start**.
4. On your iPad, go to **Settings → General → VPN & Device Management** and trust your Apple ID.

---

## Troubleshooting

- **"Untrusted Developer" popup:** Open **Settings → General → VPN & Device Management**, tap your Apple ID, and tap **Trust**.
- **App closes immediately after 7 days:** Free Apple ID signatures expire after 7 days. Open SideStore / AltStore and tap **Refresh All** — your saved servers, bookmarks, Keychain tokens, and SSH keys remain intact.
- **Need to back up settings before reinstalling?** Open **DevDeck → Settings → Export Workspace JSON** and save the file to the Files app. (Tokens and SSH private keys stay in iOS Keychain and are never included in the JSON backup.)

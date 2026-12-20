## 👻 ShadowText v__VERSION__

Hide a secret message inside ordinary text using invisible zero-width characters. Optional **AES-256** encryption and **LZString** compression. Works **100% offline** and is fully compatible with the original [web version](https://github.com/CarlosPeterDev/Hide-messages/blob/main/index.html).

### ⬇️ Downloads

| File | Use it for |
|---|---|
| **`ShadowText-v__VERSION__-arm64-v8a.apk`** | ✅ **Most phones** (any phone from roughly 2017 onwards) |
| `ShadowText-v__VERSION__-armeabi-v7a.apk` | Old 32-bit ARM phones |
| `ShadowText-v__VERSION__-x86_64.apk` | Emulators and Intel/x86 devices |
| `ShadowText-v__VERSION__.aab` | Android App Bundle (store upload / `bundletool`) |
| `SHA256SUMS.txt` | Checksums to verify your download |

### 📲 Install
1. Download the **arm64-v8a** `.apk` on your phone (not sure? it is the right one for almost every phone).
2. Open it and allow *Install unknown apps* for your browser/file manager if asked.
3. Open **ShadowText** and start hiding messages.

### 🔐 Signing
Both files are **signed** with the repository's public demo key (`signing/shadowtext-release.p12`), so Android accepts the install and updates from later releases install over this one.

| | |
|---|---|
| SHA-256 cert fingerprint | `__CERT_SHA256__` |
| arm64-v8a APK SHA-256 | `__APK_SHA256__` |
| AAB SHA-256 | `__AAB_SHA256__` |

> The key is public on purpose, so anyone could sign a look-alike app with it. Only install builds from this repository's Releases page. For Google Play use your own upload key (see the README).

### ✨ What's new in v__VERSION__
- **Share to ShadowText** from any app, and **Decode with ShadowText** in the text-selection menu
- **Messenger survival test** to check whether a chat app keeps the invisible characters
- **Compact method** (variation selectors): about 6x shorter output, survives some apps that clean zero-width text
- **Damage detection**: tells you when an app removed or altered the hidden characters instead of saying "wrong password"
- **Password tools**: show/hide, strength meter, generator; keyboard learning is switched off on secret fields
- **History** (encrypted on the phone, with a switch to turn it off) and **presets**
- **Auto cover text** when you leave the cover empty, **QR code**, **Arabic + RTL**, **light theme**
- Smaller downloads: one APK per CPU type
- Compatibility tests against vectors from the original JavaScript still run on every build

<sub>Built by GitHub Actions from commit `__SHA__` on __DATE__.</sub>

<div align="center">

<img src="docs/banner.svg" alt="ShadowText" width="100%"/>

### Hide a secret message inside any ordinary text. Invisibly.

[![Build & Release](https://github.com/CarlosPeterDev/Hide-messages/actions/workflows/build.yml/badge.svg)](https://github.com/CarlosPeterDev/Hide-messages/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/CarlosPeterDev/Hide-messages?color=00fff5&label=release)](https://github.com/CarlosPeterDev/Hide-messages/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/CarlosPeterDev/Hide-messages/total?color=ff00a8)](https://github.com/CarlosPeterDev/Hide-messages/releases)
![Platform](https://img.shields.io/badge/platform-Android%207.0%2B-3DDC84?logo=android&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.35-02569B?logo=flutter&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-bf00ff)](LICENSE)

**[⬇️ Download the APK](https://github.com/CarlosPeterDev/Hide-messages/releases/latest)** · [Releases](https://github.com/CarlosPeterDev/Hide-messages/releases) · [How it works](#-how-it-works) · [Build it yourself](#-build-it-yourself)

</div>

---

## ✨ What is ShadowText?

ShadowText is a **text steganography** app. You type a normal-looking sentence (the *cover text*) and a *secret*. The app returns a message that looks **identical** to the cover text, but carries the secret inside as invisible Unicode characters. Send it in any chat, post, or note. Whoever has ShadowText pastes it back and the secret appears.

> **Cover text:** `Hey, are we still on for lunch tomorrow?`
> **What you send:** `Hey, are we still on for lunch tomorrow?` *(same to the eye, plus a hidden payload)*

It started as a single-file web page and is now a **native Flutter Android app**. It is **100% offline**: no accounts, no servers, no analytics, no network permission.

## 🧩 Features

| | |
|---|---|
| 👻 **Zero-width encoding** | The secret is written with `U+200B`, `U+200C`, `U+200D`, `U+FEFF`, none of which are visible. |
| 🧬 **Compact method** | Optional encoding with Unicode variation selectors: one invisible character per byte, about 6x shorter, and it survives some apps that clean zero-width text. |
| 🔐 **AES-256-GCM encryption** | Optional password. Key derived with PBKDF2-HMAC-SHA256 (100 000 iterations). |
| 📦 **LZString compression** | Shrinks long secrets so fewer invisible characters are needed. |
| 🌫️ **Scatter mode** | Spreads the invisible characters across the whole text instead of one spot. |
| 🌍 **Full Unicode** | Emoji 🌟, Arabic العربية, Chinese 中文 all work, in the cover text and the secret. |
| ⤵️ **Share to ShadowText** | Share text from any app straight into the decoder, or select text anywhere and tap **Decode with ShadowText**. |
| 🧪 **Messenger survival test** | Checks whether a chat app keeps or strips the invisible characters before you rely on it. |
| 🩹 **Damage detection** | If an app removed or changed part of the payload, you are told that, instead of a confusing "wrong password". |
| 🔎 **X-Ray view** | Reveals every hidden bit of a pasted text. |
| 🗺️ **Char map** | Shows the code points that make up the payload. |
| 📊 **Suspicion gauge** | Warns when the secret is too big compared with the cover text (SAFE, SUSPICIOUS, CRITICAL). |
| ✨ **Auto cover text** | Leave the cover empty and a harmless everyday sentence is used (or tap **Suggest**). |
| 🔑 **Password tools** | Show/hide, strength meter, one-tap generator. Keyboard suggestions and learning are switched off on secret fields. |
| 🕘 **History** | Optional, stored only on the phone, encrypted with a key held in the Android Keystore. Passwords are never saved, and the secret is not stored for password-protected messages. Can be turned off. |
| 💾 **Presets** | Save your favourite option combinations (never the password). |
| 📋 **Copy, Share, Save, QR** | Copy, share to any app, save as `.txt`, or show a QR code (short messages). |
| ⎘ **Paste and Import** | Paste from the clipboard (auto-decodes) or import a `.txt`. |
| 🌐 **English and Arabic** | Full Arabic interface with right-to-left layout. |
| 🎨 **Dark neon and light themes** | Plus switches for sounds, the matrix animation and the animated background. |
| 🔁 **Web compatible** | The default method reads and writes the exact same format as the original web version. |

## 📱 Install

1. Open the [latest release](https://github.com/CarlosPeterDev/Hide-messages/releases/latest) on your phone.
2. Download **`ShadowText-vX.Y.Z-arm64-v8a.apk`**. It is the right one for almost every phone. (`armeabi-v7a` is for very old 32-bit phones, `x86_64` for emulators.)
3. Open it. If Android asks, allow *Install unknown apps* for your browser or file manager.
4. Done. Updates from later releases install over the old version (same signing key).

Requires **Android 7.0 (API 24)** or newer.

Optionally verify the download against `SHA256SUMS.txt` from the release.

## 🕹️ How to use

### Encode
1. Type the **Visible Text** everybody will see.
2. Type the **Secret Message**.
3. Optional: turn on **Scatter** or **Compress**, and set an **AES-256 password**.
4. Tap **Encode Message**, then **Copy**, **Share** or **Save .txt**.

### Compact method and the survival test
Some chat apps delete zero-width characters. Open the **Test** tab, pick a method, create a test message, send it to yourself in that app, copy it back and tap *Check clipboard*. It tells you whether the app kept everything, damaged it, or stripped it. If one method fails, try the other, or send the `.txt` file.

### Decode
1. Open the **Decode** tab and **paste** the text (pasting decodes automatically), or use **Paste** / **Import .txt**.
   You can also share text from another app to ShadowText, or select text and choose **Decode with ShadowText**.
2. If it was encrypted, type the password and tap **Decode Message**.
3. The secret is revealed, with the visible text shown separately.

## 🔬 How it works

```mermaid
flowchart LR
    A[Secret text] --> B{Compress?}
    B -- yes --> C[LZString UTF-16]
    B -- no --> D[UTF-8 bytes]
    C --> D
    D --> E{Password?}
    E -- yes --> F[AES-256-GCM<br/>PBKDF2 100k]
    E -- no --> G[flags + data]
    F --> G
    G --> H[Bytes to zero-width bits]
    H --> I[Inject into cover text<br/>after 1st char or scattered]
    I --> J[Looks like the cover text]
```

**Payload layout.** `flags(1 byte) | data`. Flag `0x01` means compressed, `0x02` means encrypted. When encrypted, `data` is `salt(16) | iv(12) | ciphertext | tag(16)`.

**Bit encoding.** Each byte becomes 8 invisible characters, with a delimiter between bytes and a marker at the start:

| Character | Code point | Meaning |
|---|---|---|
| Zero Width No-Break Space | `U+FEFF` | start of payload |
| Zero Width Space | `U+200B` | bit `0` |
| Zero Width Non-Joiner | `U+200C` | bit `1` |
| Zero Width Joiner | `U+200D` | byte separator |

**Compact method.** Every byte becomes one variation selector: bytes 0-15 use `U+FE00`-`U+FE0F`, bytes 16-255 use `U+E0100`-`U+E01EF`. The payload starts with the magic bytes `ST` so ordinary emoji selectors are never mistaken for a message.

With the default zero-width method every payload byte costs 9 invisible characters (about 27 bytes of UTF-8), so long secrets grow fast. Use **Compress** and watch the **gauge**.

## ⚠️ Honest limitations

- This is **obscurity, not magic**. Anyone who knows to look for zero-width characters (or uses an X-Ray tool) can see that *something* is there. Use a **password** if the content matters.
- Some apps and websites **strip or normalise** invisible characters (certain social networks, some chat apps, some text editors). If they do, the secret is destroyed. Use the **Test** tab first, or send the `.txt` file instead.
- Without a password the payload is **not encrypted**, only hidden.
- A **lost password cannot be recovered**.
- Do not rely on this for life-or-death secrecy.

## 🛠️ Build it yourself

Everything is built by GitHub Actions on every push to `main` (see [`.github/workflows/build.yml`](.github/workflows/build.yml)):

1. generate the Android scaffold, install dependencies, analyze
2. **run the compatibility tests** (golden vectors produced by the original JavaScript, plus round trips and damage detection)
3. generate launcher icons, wire up signing and the share-intent bridge
4. build **signed APKs** (one per CPU type) and a **signed AAB**
5. verify both signatures (`apksigner`, `jarsigner`)
6. publish a GitHub Release with the files, checksums and notes

You can also trigger it manually from the **Actions** tab (*Run workflow*).

To build locally you need Flutter 3.35+, JDK 17 and Python 3:

```bash
flutter create --platforms=android --org com.carlospeter --project-name shadowtext .
git checkout -- lib test pubspec.yaml analysis_options.yaml .gitignore README.md
rm -f test/widget_test.dart
flutter pub get
dart run flutter_launcher_icons
python3 tool/configure_android.py      # wires up release signing
flutter test
flutter build apk --release --split-per-abi   # build/app/outputs/flutter-apk/
flutter build appbundle --release      # build/app/outputs/bundle/release/app-release.aab
```

### 🔑 About the signing key

Releases are signed with [`signing/shadowtext-release.p12`](signing), a **deliberately public** key (alias `shadowtext`, password `shadowtext`). It exists only so Android will install the app and accept updates. **Because anyone can use this key, it proves nothing about who built a file.** Download only from this repository's Releases.

To sign with your own private key, set `SIGNING_KEYSTORE`, `SIGNING_STORE_PASSWORD`, `SIGNING_KEY_ALIAS` and `SIGNING_KEY_PASSWORD` (for example as GitHub Actions secrets) and the build uses them instead. For Google Play, use Play App Signing with your own upload key.

## 🗂️ Project layout

```
lib/
  main.dart               app entry
  audio.dart              sound effects
  store.dart              settings, presets, encrypted history
  l10n.dart               English / Arabic strings
  incoming.dart           text shared from other apps
  cover_text.dart         suggested cover sentences
  stego/
    shadow_text.dart      encode / decode engine
    lzstring.dart         Dart port of lz-string (UTF-16)
    aes.dart              AES-256-GCM + PBKDF2
  ui/                     neon theme, widgets, pages, home page
test/                     compatibility tests + golden vectors
tool/                     vector generator, Android patcher (signing, share intents)
signing/                  public demo keystore
index.html                the original single-file web version
```

The original web version is kept as [`index.html`](index.html) and still works. Messages are interchangeable between the web page and the app. The app differs in one small way: if the cover text starts with an emoji, the web version inserted the payload in the middle of that emoji's UTF-16 pair; the app inserts it after the whole emoji. Both decode correctly.

## 🙏 Credits

- [lz-string](https://github.com/pieroxy/lz-string) by Pieroxy (MIT), the algorithm ported to Dart
- [PointyCastle](https://pub.dev/packages/pointycastle) for AES-GCM and PBKDF2
- [qr_flutter](https://pub.dev/packages/qr_flutter), [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage), [share_plus](https://pub.dev/packages/share_plus), [file_picker](https://pub.dev/packages/file_picker), [audioplayers](https://pub.dev/packages/audioplayers)
- Fonts [Orbitron](https://fonts.google.com/specimen/Orbitron) and [Share Tech Mono](https://fonts.google.com/specimen/Share+Tech+Mono) under the SIL Open Font License (see `assets/fonts`)

## 📄 License

[MIT](LICENSE) © CarlosPeterDev

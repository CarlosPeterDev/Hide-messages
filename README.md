# Hide Messages

A browser-based text steganography tool for encoding and decoding hidden text inside ordinary-looking text using zero-width Unicode characters.

## Features

- Encode a hidden message into visible text using zero-width characters.
- Decode supported encoded text and extract its visible and hidden parts.
- Optional AES-256 encryption with a password.
- Optional LZString compression.
- Scatter hidden characters through the visible text.
- Copy encoded output or download it as a plain-text TXT file.
- Inspect invisible characters with the X-Ray view and character map.
- View basic output statistics and a hidden-to-visible size indicator.

## How to use

### Encode

1. Enter visible text and the message to hide.
2. Optionally enable compression and set an encryption password.
3. Select **Encode Message**.
4. Copy the result or download it as a TXT file.

### Decode

1. Paste encoded text into the Decode tab.
2. If the message was encrypted, enter its password.
3. Select **Decode Message** (pasting also triggers an automatic decode attempt).
4. Review the extracted visible and hidden text.

## Important notes

- This is text steganography, not a guarantee that a message will remain undetected or survive every messaging platform.
- Some apps remove or normalize zero-width characters, which can corrupt an encoded message.
- Encryption is optional. Without a password, the hidden payload is not encrypted.
- Keep the password safe; encrypted content cannot be recovered without the correct password.

## Privacy

Encoding and decoding run in the browser. Do not treat the tool as a secure channel for highly sensitive information, and use a trusted device when handling private messages.

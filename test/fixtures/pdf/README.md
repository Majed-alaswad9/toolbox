# Encrypted PDF fixtures

One-page PDFs encrypted by other writers, so Unlock PDF is tested against files Toolix did not write. The page is two filled rectangles drawn by Core Graphics. None holds personal data.

| File | Writer | Encryption | User password | Owner password |
| --- | --- | --- | --- | --- |
| `rc4-40-r2.pdf` | pypdf 6.16.1 | RC4 40-bit, revision 2 | `pyUser` | `pyOwner` |
| `rc4-128-r3.pdf` | pypdf 6.16.1 | RC4 128-bit, revision 3 | `pyUser` | `pyOwner` |
| `rc4-restricted.pdf` | pypdf 6.16.1 | RC4 128-bit, revision 3 | none | `pyOwner` |
| `aes128-r4.pdf` | macOS PDFKit | AES-128, revision 4 | `userAES` | `ownerAES` |
| `aes128-restricted.pdf` | macOS Core Graphics | AES-128, revision 4, printing and copying denied | none | `owner` |
| `rc4-40-r3-apple.pdf` | macOS Core Graphics | RC4 40-bit, revision 3 | `user40` | `owner40`, which neither PDFKit nor Toolix accepts |

The pypdf files also carry the title `Plan سر 2026` and a bookmark `Intro`. The Apple files carry the title `Plan`.

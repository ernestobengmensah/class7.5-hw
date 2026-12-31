# Evidence

- `raw/`: original screenshots. They may show IDs or emails. **Gitignored, never committed.**
- `redacted/`: safe-to-share copies. Committed.

Naming: `<part>_<nn>_<what-it-proves>.png`, for example `02-verify_02_rdp-whoami-azuread-amosw.png`.
The same file name goes in both folders. Each part's `notes.md` refers to files by name.

Never capture passwords, one-time passwords, client secrets, tokens, QR codes for
Authenticator registration, or recovery codes. Not even in `raw/`.

# Development Guidelines

Version: 2026.11.1

- Use English for documentation, comments, CLI messages and commit messages.
- Develop on Debian 13 using Vim or VSCodium; target Bash 4.4 and jq 1.5 for native DSM tools.
- Use UTF-8, LF, final newline and four-space shell indentation.
- Use CalVer YYYY.MM.n, starting at 1 each month; keep release tags, code and documentation aligned.
- Set a deterministic PATH and LC_ALL=C; never rely on interactive profiles. Quote expansions and use arrays for command arguments. Avoid eval and sourcing untrusted configuration.
- Detect capabilities at runtime. Distinguish optional absence from required failure. Preserve command exit status and report incomplete collection.
- Keep stdout for report data and stderr for diagnostics. Never invoke sudo implicitly. Review code and trusted paths before privileged execution.
- Inventory and audit must not intentionally change configuration. Apply tools require explicit change intent and verification.
- Run bash -n, ShellCheck and automated tests before lab integration. Test standard and extended modes, restricted PATH and missing tools. Do not equate Linux smoke tests with DSM validation.
- Keep real inventories and secrets outside the public repository. Review git diff --cached before committing.
- Test by SSH streaming before publishing. Release only after lab review; deploy a reviewed commit and record its ID.

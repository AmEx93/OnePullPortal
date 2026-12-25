# Code signing policy (proposed; not yet approved)
One Pull Portal is currently applying to SignPath Foundation. **No SignPath certificate or signed release is available yet.** The current public source preview is not an installable release.

- Maintainer / prospective review and signing approver: [AmEx93](https://github.com/AmEx93). Signing approval remains manual; external changes must be reviewed. MFA must be enabled and verified before enabling signing.
- A GitHub-hosted CI build checks the source, compiles the client and creates the MSIX. A future signing job will only submit a verifiable reviewed build; never a locally uploaded executable. Publishing is a separate manual decision.
- No unsigned installers, old custom updater, Defender exclusions, or changes in Windows trust or security settings will be distributed.
- Current [privacy notice](https://onepullportal.duckdns.org/#datenschutz). RC5 introduces an explicit opt-in before community API requests, including when reconnecting with old settings or an edited server address. The party responsible for the service and retention/deletion details still need a formal privacy review.
- Store the SignPath credentials only in the approved secret store when the account is approved; no credentials in source code or build logs.

## Security reporting
Please report potential security defects privately via GitHub private vulnerability reporting if enabled. Do not include private player data, access tokens, or signing secrets in public issues. Prioritise investigation over releasing a new binary.

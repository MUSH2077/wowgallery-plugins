## Change and verification

- [ ] Describe the behavior and tests, including failure and migration paths.
- [ ] Identify new data flows, domain or permission changes, attribution and license.
- [ ] Exclude secrets, real user data and private build artifacts.
- [ ] Update affected documentation in both languages.

- [ ] Identify existing host, SDK, plugin and in-progress implementations checked for reuse. Explain any new abstraction without exposing private paths.
- [ ] Record the local acceptance scope and who will close out task-owned branches, worktrees and builds after merge.

## Release boundary

- [ ] This PR only integrates source. Signing, tags, drafts, public releases and catalog changes each require explicit owner authorization.
- [ ] Required plugin version changes are documented. The signed catalog stays unchanged.
- [ ] For major plugin catalog, SDK, or runtime updates, reviewed and updated `README.md`, `README.en.md`, and `docs/assets/` as needed.

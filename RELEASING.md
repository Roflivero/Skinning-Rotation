# CurseForge releases

Project: [Skinning Rotation](https://www.curseforge.com/wow/addons/skinning-rotation), ID **1840984**.
Source repository: https://github.com/Roflivero/Skinning-Rotation

## One-time setup
1. In the CurseForge author project's Source tab, choose GitHub and enter this repository URL.
2. Select automatic packaging from the external repository, **tags only**.
3. Follow CurseForge's [official webhook instructions](https://support.curseforge.com/support/solutions/articles/9000197281-automatic-packaging). Generate a dedicated CurseForge token and add the repository webhook in GitHub settings using the project ID above.
4. Keep tokens only in the private webhook/settings flow. Never commit them or paste them in issues or chat.
5. Keep TLS certificate verification enabled. Confirm a successful webhook delivery and CurseForge build before relying on automation.

## Verified setup (2026-12-01)

The GitHub repository webhook is active for push events with TLS certificate verification enabled. CurseForge is configured for **tagged commits only**. The first beta tag, `1.4.0-beta1`, points to commit `052669d1da50c9fee2be2bfea7cd23d5673efabd`.

The real tag-push delivery returned HTTP 200 with `success: true`. CurseForge build **393274** completed and produced file **9955021**, `SkinningRotation-1.4.0-beta1.zip`, classified **Beta / WoW Forever 1.60.1**. The downloaded archive contains exactly eight intended files under `SkinningRotation/`; 80 simulated Lua 5.1 tests passed against its packaged code. It has **not** been verified in game.

Packaging success and public availability are separate: each file must still pass CurseForge moderation. Check its current status before announcing availability. Active AV/PvP chat messaging lockdown still blocks live group synchronization.

The packager's `license-output` setting writes CurseForge's All Rights Reserved notice into the archive. The repository retains the full authored LICENSE.txt. Never put tokens or private configuration in this repository.

## Each release
1. Update the TOC version and CHANGELOG.md; keep runtime diagnostics consistent.
2. Run the tests and local package builder. Inspect the archive and perform relevant in-game checks.
3. Commit reviewed changes.
4. Push a tag containing `beta` for beta packages, for example `1.4.0-beta1`. Tags containing `alpha` produce alpha packages. A stable version tag without those words is a release.
5. Verify the resulting file type, Forever 1.60.1 game version, archive root `SkinningRotation/` and moderation/publication status on CurseForge.

Do not turn every development commit into a stable release. The repository name contains a hyphen, while the installable folder is `SkinningRotation`; .pkgmeta sets this explicitly.

# Maintaining QuartzField

## What the policy controls

The [reviewable policy](../policy/compatibility.json) records the pinned FineWine archive and seven runtime files, the two channel launcher archives and executables, and selected game hashes. The Bilibili 1.7.2 game entry is a local reference from an installation verified by the official launcher. It is not an attestation from the publisher. The check applies only when the game version and publisher list digest both match. Other builds still use the publisher list and file-header checks.

[Policy.swift](../Sources/FieldCore/Policy.swift) accepts a bounded, signed data envelope. Its Ed25519 public key is compiled into the client. The envelope includes the original JSON bytes and a detached signature, both encoded as Base64. The policy cannot provide a shell command, a new download host or an arbitrary path to read. The signed archive digest must match the runtime pinned by this build.

- The client checks the [Cloudflare static asset](https://quartzfield-releases.coqimax.workers.dev/v2/policy.json) and uses the [repository mirror](https://raw.githubusercontent.com/LaokeQwQ/QuartzField/main/edge/public/v2/policy.json) as a fallback. A verified policy is stored atomically. An older revision or a changed policy with the same revision cannot replace it.
- An invalid response needs a valid alternative. If neither endpoint is reachable, a previously verified or bundled policy is used. Offline users can miss a recent pause. The game list check still needs the publisher API. There is no guaranteed global propagation time.
- The app checks the policy before starting a new launcher. A pause cannot stop an already running launcher or game. It does not cover other apps or the official launcher when opened independently.
- The default profile keeps synchronous submits and disables fast math. Driver defaults use fast math mode 2. The experimental profile changes only synchronous submits to 0. Keep MoltenVK for this title, as in the [FineWine game profile](https://github.com/stoicswe/FineWine/blob/3.5.1/finewine-app/Sources/FineWineCore/GameFixes.swift). Do not assume a common Vulkan cache works on different GPUs or drivers. See the [Vulkan pipeline cache header specification](https://docs.vulkan.org/spec/latest/chapters/pipelines.html).
- No app analytics, fleet-wide crash counters, shared pipeline caches, webhooks or cloud storage buckets are required. Workers serve public catalogs. The upstream CDNs serve the binaries. The Worker account's usage limits still apply.

## Signing and recovery

Verify from the repository root with `swift scripts/sign-policy.swift --verify`. A normal build only needs the public key. Never put a signing key in Git, Actions, logs or release assets.

The original signing tool is installed locally at `~/Library/Application Support/QuartzField-Signing/policy-signer`. The tool created a non-synchronizing generic password in the local macOS Keychain, service `io.github.LaokeQwQ.QuartzField.policy.v1`, account `manifest-signer`. Keep that tool and Keychain available. This is a local signing identity, separate from Apple code signing. A different binary may be denied access by Keychain. For a new trust root, use a fresh project-specific Keychain identity and a new release with the new public key. Never reset the existing identity in place.

1. Independently verify package versions and expected hashes. Update the JSON and increment the revision. To pause launches, add `official` or `bilibili` to `disabledChannels`, or one of `conservative`, `standard`, `asynchronous` to `disabledProfiles`. To restore access, remove the corresponding value and issue a higher revision.
2. Review the diff. From the checkout root, run the trusted local tool with `--sign`, then `swift scripts/sign-policy.swift --verify`, `swift test` and `node --test edge/test.mjs`.
3. Publish the JSON and envelope together. Deploy the reviewed contents of [edge](../edge) with Wrangler on the authorized account. Check the live bytes against the signed envelope and verify the two channel routes and the release route. The GitHub release workflow has no Cloudflare credentials and does not deploy Workers.
4. For a runtime upgrade, update the client pins and issue a compatible policy and application together. Older clients reject mismatched runtime identifiers. Keep a working recovery path for them. Test a clean install and both channels before recommending a new build.

## Release checks

Run `./scripts/package.sh 0.2.0-beta.1` without local media, then `python3 scripts/audit-release.py dist/QuartzField.app`. Also verify the GitHub DMG against its published SHA-256. Signing the compatibility policy does not sign the release DMG. Prerelease apps have ad hoc code signatures and are not notarized.

For a graphics regression, record the app and game versions, the profile, scale, frame cap, and whether the cache was warm. Compare the same scene. Never submit account identifiers, temporary download links, raw logs or the contents of the Wine prefix.

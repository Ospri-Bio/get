# OSPRI developer starter

One line gets any machine ready to work on OSPRI code: a new Mac, a Linux box, a cloud VM, a machine you reach over SSH, or Windows.

**Mac or Linux:**

```bash
curl -fsSL https://get.ospribrain.com | bash
```

**Windows (PowerShell):**

```powershell
irm https://get.ospribrain.com/win | iex
```

The starter installs Homebrew (or Git on Windows) and the GitHub CLI, signs you in to GitHub, fetches the private setup kit [`Ospri-Bio/ospri-dev-setup`](https://github.com/Ospri-Bio/ospri-dev-setup), and hands over to `ospri setup`. After that, `ospri` works from any folder.

## No browser (SSH, cloud machines, a headless Mac)

Nothing extra to do. When the starter sees there is no browser, GitHub and AWS each show a short code and a link. Open the link on your phone or laptop, type the code, and the machine carries on.

## Agents (Devin and similar) and CI

Nobody is there to type a code, so pass the sign-ins in the environment and add `--yes`:

```bash
GH_TOKEN=... AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... \
OSPRI_GIT_NAME="Devin" OSPRI_GIT_EMAIL="devin@..." \
bash -c "$(curl -fsSL https://get.ospribrain.com)" -- --yes
```

- `GH_TOKEN` needs read access to the Ospri-Bio repos, and write access if the agent pushes.
- Give the agent its own AWS keys with only the access it needs (for Brain: reading its three secrets and the Auth0 Terraform state). Never give it the administrator role people use.
- Store these as the agent platform's secrets, not in a repo or a chat.

## Why this repo is public

A brand-new machine can't read a private repo until it has signed in to GitHub. This starter is the part that signs it in, so it has to be public. It contains no secrets, no account numbers and no company details. Everything OSPRI-specific lives in the private kit.

## Publishing at get.ospribrain.com (Cloudflare)

The address is a redirect to the raw files in this repo, so a change pushed here goes live within about five minutes. Nothing else needs hosting. One-time setup in the Cloudflare dashboard for `ospribrain.com`:

1. **DNS → Records → Add record.** Type `AAAA`, name `get`, IPv6 address `100::`, Proxy status **Proxied** (orange cloud). The address is a placeholder that Cloudflare documents for records that exist only to carry rules.
2. **Rules → Redirect Rules → Create rule** (single redirect). Make two:

   | Rule name | When incoming requests match | Then: static URL | Status |
   |---|---|---|---|
   | get: mac and linux | Hostname equals `get.ospribrain.com` **and** URI Path equals `/` | `https://raw.githubusercontent.com/Ospri-Bio/get/main/get.sh` | 302 |
   | get: windows | Hostname equals `get.ospribrain.com` **and** URI Path equals `/win` | `https://raw.githubusercontent.com/Ospri-Bio/get/main/get.ps1` | 302 |

3. Check it: `curl -fsSL https://get.ospribrain.com | head -3` should print the first lines of `get.sh`.

Until the address exists, the raw links work the same way:

```bash
curl -fsSL https://raw.githubusercontent.com/Ospri-Bio/get/main/get.sh | bash
```

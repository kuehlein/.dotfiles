# Secrets Management

This NixOS configuration uses [sops-nix](https://github.com/Mic92/sops-nix) for managing secrets like API keys, passwords, and credentials.

## Key model

Secrets are encrypted to **age recipients**, of two kinds (see `.sops.yaml`):

| Recipient | Lives in | Decrypts |
|---|---|---|
| **Host key** (`&t490`) | `/etc/ssh/ssh_host_ed25519_key` (root-only) | **system / shared** secrets, deployed by root at boot — currently `secrets/secrets.yaml` (the GitHub SSH key) |
| **Per-user keys** (`&kuehlein`, `&work`) | each user's `~/.config/sops/age/keys.txt` (`0600`, **never committed**) | that user's **own** file — `secrets/personal.yaml`, `secrets/work.yaml` |

Each `secrets/<file>.yaml` is encrypted to exactly the recipients listed for it. A non-admin user holds only its own key, so `work` can decrypt `work.yaml` but **not** `secrets.yaml` or `personal.yaml`. (The `kuehlein` admin can still `sudo`-read anything — the accepted model; per-user keys stop the *non-admin* user, not root.)

> **Status:** the keys and `.sops.yaml` rules are in place, but there are no per-user secrets yet. `secrets.yaml` (host key) is the only live secret file. Create + deploy a per-user secret the day you need one — see [Per-user & per-contract secrets](#per-user--per-contract-secrets).

## Quick Start

### View/Edit Secrets

**Important:** Secrets are encrypted with the system's SSH host key, which only root can read.

```bash
# Edit encrypted secrets (will open in $EDITOR)
sudo nix-shell -p sops ssh-to-age --run 'SOPS_AGE_KEY_FILE=<(ssh-to-age -private-key -i /etc/ssh/ssh_host_ed25519_key) sops secrets/secrets.yaml'
```

### Add a New Secret

1. Open the secrets file (with sudo):
   ```bash
   sudo nix-shell -p sops ssh-to-age --run 'SOPS_AGE_KEY_FILE=<(ssh-to-age -private-key -i /etc/ssh/ssh_host_ed25519_key) sops secrets/secrets.yaml'
   ```

2. Add your secret in YAML format:
   ```yaml
   my-new-secret: "secret-value-here"
   ```

3. Save and close - sops automatically re-encrypts

### Use a Secret in NixOS

Edit `/etc/nixos/modules/system/secrets.nix`:

```nix
sops.secrets."my-new-secret" = {
  owner = "kuehlein";
  group = "users";
  mode = "0400";  # Read-only for owner
};
```

The secret will be available at: `/run/secrets/my-new-secret`

### Use in a Service

```nix
systemd.services.my-service = {
  script = ''
    export SECRET=$(cat /run/secrets/my-new-secret)
    # Use $SECRET here
  '';
};
```

## Per-user & per-contract secrets

Each user keeps its own encrypted file, decryptable only by that user's key.

### Edit your own secrets

Run **as that user** — no root needed; sops finds your key at `~/.config/sops/age/keys.txt` and the recipients from `.sops.yaml`:

```bash
sops secrets/personal.yaml     # as kuehlein
sops secrets/work.yaml         # as the work user
```

The first edit of a not-yet-existing file creates it, encrypted to just your key.

### Deploy a user secret

Declaring a secret makes it appear as a file at runtime. Pick per secret:

- **User-key only (strongest isolation)** — import `sops-nix` into that user's
  home-manager config and declare the secret with their key. Only that user (and
  `sudo`) can ever decrypt it. *Caveat:* home-manager deploys on login/activation,
  so the secret lands in the user's session, not at early boot.
- **Host key (boot-time, robust)** — add `*t490` to the file's rule in
  `.sops.yaml`, run `sops updatekeys secrets/<file>.yaml`, and declare it in
  `modules/system/secrets.nix` with `owner = "<user>"`. Root deploys it at boot to
  a file the user owns. Simpler, but root/host can then decrypt it.

With no per-user secrets today, neither is wired yet.

### Add a contract's secrets

The seeded `work` contract already has its key + a `secrets/work\.yaml` rule. For a **new** contract:

1. **Generate its age key** once, as that user — reuse the age binary already in
   the store if `nix-shell` is slow for a fresh user:
   ```bash
   sudo -u <name> sh -c 'mkdir -p ~/.config/sops/age; \
     /nix/store/*-age-*/bin/age-keygen -o ~/.config/sops/age/keys.txt'
   ```
   It prints the `age1…` public line.
2. **Add its public recipient + a rule** to `.sops.yaml` (mirror `&work` / `secrets/work\.yaml`).
3. As that user: `sops secrets/<name>.yaml`, add `key: value`.
4. **Deploy** it (see [Deploy a user secret](#deploy-a-user-secret)).

## Multi-Machine Setup

### Adding a New Machine

1. **Extract the public key:**
   ```bash
   # On the new machine
   sudo cat /etc/ssh/ssh_host_ed25519_key.pub | \
     nix-shell -p ssh-to-age --run ssh-to-age
   ```

2. **Save it to the repo:**
   ```bash
   # On the main machine
   echo "age1xyz..." > secrets/keys/hosts/new-machine.txt
   git add secrets/keys/hosts/new-machine.txt
   ```

3. **Update `.sops.yaml`:**
   ```yaml
   keys:
     - &t490 age1j5stf7fgf2gfwptzn43tzma3cp7chzhuz025f98efefh4nzzuvjqgvz293
     - &new_machine age1xyz...  # Add this

   creation_rules:
     - path_regex: secrets/secrets\.yaml$
       key_groups:
         - age:
             - *t490
             - *new_machine  # Add this
   ```

4. **Re-encrypt secrets with new key:**
   ```bash
   nix-shell -p sops --run "sops updatekeys secrets/secrets.yaml"
   git add secrets/secrets.yaml .sops.yaml
   git commit -m "Add new-machine to secrets access"
   ```

Both machines can now decrypt the secrets

## Security Best Practices

### ✅ Do This

- **Commit encrypted secrets**
- **Rotate secrets** if a machine is compromised
- **Use specific permissions** - `mode = "0400"` for read-only
- **Set proper ownership** - assign secrets to the user that needs them
- **Keep private keys safe** - they never leave the machine
- **Back up the per-user age keys** - each user's `~/.config/sops/age/keys.txt` is NOT
  derivable from anything (unlike the host key), so losing one makes that user's secrets
  permanently undecryptable. Store them off-machine (e.g. a password manager). Required
  before a reinstall, or you lose the ability to decrypt `personal.yaml` / `work.yaml`.
- **Use machine-specific secrets** when appropriate

### ❌ Don't Do This

- **Never commit private keys** (`/etc/ssh/ssh_host_ed25519_key`)
- **Don't share private keys** between machines
- **Don't use `0777` permissions** on secrets
- **Don't store secrets in plain text** anywhere in the repo
- **Keep validation on** - `validateSopsFiles = true` is enabled; it checks sops-file
  *format* at eval time (not decryptability), so it never risks a lockout

## Current Secrets

This configuration currently has the following secrets encrypted and managed:

### SSH Keys (Migrated 2026-05-13)

- **GitHub SSH Key** (`ssh.github.private` / `ssh.github.public`)
  - Private key restored to: `/home/kuehlein/.ssh/id_ed25519_github`
  - Public key restored to: `/home/kuehlein/.ssh/id_ed25519_github.pub`
  - Used by: `home/personal.nix` (the `programs.ssh` GitHub block) for authentication
  - See: `modules/system/secrets.nix` for configuration

### API Tokens

Add API tokens to the secrets file:

```bash
sudo nix-shell -p sops ssh-to-age --run 'SOPS_AGE_KEY_FILE=<(ssh-to-age -private-key -i /etc/ssh/ssh_host_ed25519_key) sops secrets/secrets.yaml'
```

Example tokens:
- `github-token` - Personal access token
- `openai-api-key` - OpenAI API key
- Add any other service tokens

## Resources

- [sops-nix GitHub](https://github.com/Mic92/sops-nix)
- [SOPS Documentation](https://github.com/getsops/sops)
- [Age Encryption](https://github.com/FiloSottile/age)
- [NixOS Wiki: Secrets](https://nixos.wiki/wiki/Comparison_of_secret_managing_schemes)

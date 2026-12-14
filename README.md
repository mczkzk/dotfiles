# Dotfiles

> For more information, see [chezmoi.io](https://www.chezmoi.io/)

## Daily Workflow

**Edit files:**
1. `cvi <filename>` or edit files in chezmoi source directory directly
2. `cpush`

**Add new files:**
1. `cadd <filepath>`
2. `cpush`

**When `cpush` shows `BOTH: <file>`:**
Both the home file and the chezmoi source changed, so `cpush` stops without committing. Pick one side, then run `cpush` again:
- `chezmoi re-add ~/<file>` (keep the home version)
- `chezmoi apply ~/<file>` (keep the chezmoi source version)

**When `cpush` or `cupdate` shows `SHARED KEYS CHANGED in .claude/settings.json`:**
A setting that every PC shares was changed from inside Claude Code on this PC. `settings.json` is left as is, and everything else is still committed and pushed (or applied). The notice repeats on every run until you decide. The output shows which property changed and both values:
- Copy the new value into `.chezmoitemplates/claude-settings.json` (share it with every PC)
- `chezmoi apply ~/.claude/settings.json` (discard it)

See [dot_claude/README.md](dot_claude/README.md#settingsjson-ownership) for which settings are shared.

**Sync changes from other PCs:**
- `cupdate` (pulls, checks `settings.json` as above, then applies)

Use `cpush` and `cupdate` rather than `capply` / `chezmoi apply` alone: a plain apply resets a shared setting changed in Claude Code without asking.

> Aliases and functions are defined in [.config/zsh/](dot_config/zsh)

## Package Management

**Update Brewfile:**
- Automatic: `brew bundle dump --force` (overwrites with all installed packages + VS Code extensions)
- Manual: Check with `brew list` and `code --list-extensions`, then add lines manually

**Sync packages:**
- `brew bundle` (install new packages)
- `brew bundle cleanup --force` (remove old packages)

**Terraform is not in the Brewfile for now.** Homebrew core no longer ships it, so it has to come from HashiCorp's own tap (`tap "hashicorp/tap"` and `brew "hashicorp/tap/terraform"`), which always installs the latest version. HashiCorp's GitHub was breached on 2026-12-05 and they ask users to pause automated upgrades (HCSEC-2026-64). Add the two lines back once that advisory is lifted. On a machine that already has Terraform, do not upgrade it until then.

## Setup on New Machine

**1. Backup existing dotfiles:**
```bash
mkdir -p ~/dotfiles_backup
[ -f ~/.zshrc ] && mv ~/.zshrc ~/dotfiles_backup/
[ -f ~/.gitconfig ] && mv ~/.gitconfig ~/dotfiles_backup/
[ -d ~/.claude ] && mv ~/.claude ~/dotfiles_backup/
[ -d ~/.config ] && mv ~/.config ~/dotfiles_backup/
[ -f ~/Brewfile ] && mv ~/Brewfile ~/dotfiles_backup/
```

**2. Install the tools the dotfiles depend on:**

Install [Homebrew](https://brew.sh/) first, then:
```bash
brew install chezmoi
```
chezmoi decrypts the encrypted files with its built-in age, so the `age` command is not needed for the first apply. The Brewfile installs it later for `age-keygen`.

`.zshrc` loads oh-my-zsh and the zsh-autosuggestions plugin, and neither is in the Brewfile. Install them now, before chezmoi writes `.zshrc`, because the oh-my-zsh installer replaces an existing `.zshrc` with its own:
```bash
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
git clone https://github.com/zsh-users/zsh-autosuggestions ~/.oh-my-zsh/custom/plugins/zsh-autosuggestions
```

**3. Restore the age key for encrypted files (API keys, tokens, etc.):**

The key is backed up in a personal password manager such as 1Password or Bitwarden (not a work account, so it survives leaving a job). Restore it to `~/.config/chezmoi/key.txt` before applying. Without it, the apply in the next step stops at the first encrypted file:
```bash
mkdir -p ~/.config/chezmoi
# paste the key into ~/.config/chezmoi/key.txt, then:
chmod 600 ~/.config/chezmoi/key.txt
```
Never commit `key.txt` or paste the `AGE-SECRET-KEY-...` line anywhere. Losing it makes every encrypted file (e.g. `.jira.env`, `.config/zsh/work.zsh`) unreadable.

**4. Apply dotfiles:**
```bash
chezmoi init --apply mczkzk
```

During init, you will be prompted for `git user.name`, `git user.email`, and whether to enable the pstack and ponytail Claude Code plugins on this machine (default: yes).
Use your GitHub noreply address for personal use (find it at [GitHub Email Settings](https://github.com/settings/emails)).

Example:
```
git user.name? mczkzk
git user.email? 22053988+mczkzk@users.noreply.github.com
```

**5. Install packages:**
```bash
brew bundle --file ~/Brewfile
```
Then open a new terminal so the new `.zshrc` is loaded.

**6. Set up what chezmoi does not manage:**

- **GitHub access**: `gh auth login`, and an SSH key if you clone over SSH
- **Node**: install a version with `nodenv install <version>` and `nodenv global <version>`. The MCP servers below start through `npx`
- **Claude Code**: install it (`curl -fsSL https://claude.ai/install.sh | bash`), then run `claude` and log in. The Brewfile only installs the VS Code extension
- **Claude Code plugins**: `settings.json` lists the enabled plugins. Open `/plugin` and install any that are missing
- **MCP servers**: these live in `~/.claude.json`, which is not managed. Register them per machine:
  ```bash
  claude mcp add --scope user chrome-devtools -- npx chrome-devtools-mcp@latest
  claude mcp add --scope user playwright -- npx @playwright/mcp@latest
  ```
  `/e2e-verify` and `/e2e-record` need playwright. Slack and Atlassian are connected from the claude.ai account, not here
- **Codex CLI**: installed by the Brewfile (`cask "codex"`). Run `codex login` once. Used by `/mczkzk:code-review` and the codex plugin. Keep it up to date with `brew upgrade`: macOS blocks old builds as malware once OpenAI revokes the certificate they were signed with

### Setting up encryption from scratch (first machine only)

```bash
age-keygen -o ~/.config/chezmoi/key.txt
```
Then add the `recipient` (public key) to `.chezmoi.toml.tmpl` and encrypt files. Run `chmod 600` first so chezmoi records the file as `private_` and keeps other users from reading it after deploy:
```bash
chmod 600 ~/.claude/.jira.env
chezmoi add --encrypt ~/.claude/.jira.env
```

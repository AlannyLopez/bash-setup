# Dots files I have created for personal usage.

Here's what the prompt looks like after setup, on each OS (see [Prompt](#prompt)):

![The prompt after setup, colored per OS](docs/prompt-colors.png)

### Setup

#### One-line install
```
curl -fsSL https://raw.githubusercontent.com/AlannyLopez/bash-setup/main/get | bash
```
No curl? Use `wget -qO- https://raw.githubusercontent.com/AlannyLopez/bash-setup/main/get | bash`.
It downloads the repo to a temporary folder (git isn't needed) and runs
`./install` from it, so it backs up and re-installs exactly like the steps
below. Run the same line again to update. To install another branch or tag,
put `BASH_SETUP_REF=<name>` before `bash`.

#### One-line update
```
curl -fsSL https://raw.githubusercontent.com/AlannyLopez/bash-setup/main/update | bash
```
Installs the latest version like the line above, and also merges your old
history logs and cleans secrets out of them (`--clean-history`, see
[Secret redaction](#secret-redaction)). Use it the first time you install on a
machine that already has history, too.

#### Install the base bash env automatic install
Run `./install`. It copies `./bash` to `~/.bash` and links `~/.bashrc` and
`~/.bash_profile` to it. On the first install your existing `~/.bashrc`,
`~/.bash_profile`, `~/.bash_logout` and `~/.bash` are moved into
`~/.bash/backup`. Running it again updates the files and keeps your backup,
`~/.bash/modules` and `~/.bash/persistent` history log.

#### Manual Install
Backup your files then do the following:
```
cp -R ./bash ~/.bash
ln -s ~/.bash/rc ~/.bashrc
ln -s ~/.bash/profile ~/.bash_profile
```

### Removal

#### Automatic Removal
Run `./uninstall`. It removes the links, moves `~/.bash` to a temporary
directory (the path is printed), restores everything from `~/.bash/backup`, and
keeps your history log as `~/.bash_persistent_history`.

#### Manual Removal
Everything of importance is in ~/.bash, we can remove it and the symlinks,
restoring is up to you, if installed with the script, there will be a backup
directory in `~/.bash` with any bash files we stashed away on install.
```
rm -r ~/.bash
rm ~/.bashrc
rm ~/.bash_profile
```

### Persistent history
Every command is appended to `~/.bash/persistent` with a timestamp (`catper`,
`taiper` and `greper <pattern>` read it). It is only ever appended to, never
trimmed, regardless of `HISTSIZE`. The file is only readable by you. Start a
command with a space to keep it out of the log.

#### Secret redaction
Before a command is saved, anything that looks like a secret is replaced with
`__REDACTED__`, both in `~/.bash/persistent` and in the normal bash history
(`~/.bash_history` and up-arrow):

```
export GITHUB_TOKEN=ghp_abc...        ->  export GITHUB_TOKEN=__REDACTED__
DB_PASSWORD='x' ./migrate             ->  DB_PASSWORD=__REDACTED__ ./migrate
mytool --api-key=abc                  ->  mytool --api-key=__REDACTED__
curl -H "Authorization: Bearer abc"   ->  curl -H "Authorization: Bearer __REDACTED__"
psql postgres://me:hunter2@db/app     ->  psql postgres://me:__REDACTED__@db/app
```

Names containing words like `TOKEN`, `SECRET`, `PASSWORD`, `PASS`, `API_KEY`,
`CREDENTIALS`, `AUTH` or ending in `_KEY` are redacted, as are well known token
formats (GitHub, GitLab, Slack, AWS, OpenAI/Anthropic, Google, npm). Start a
command with a space to keep it out of history completely.

`./install --clean-history` does this for everything in one go: it merges
`~/.bash/persistent`, the `~/.bash_persistent_history` left by `./uninstall`
and the pre-install backup's log into `~/.bash/persistent` (in time order,
duplicates dropped), then redacts secrets in it, in the backup copy and in
`~/.bash_history`. The originals are copied to
`~/.bash/history-backups/<date>/` first; delete that folder once you've checked
the result, since it still holds the secrets.

To clean secrets already saved in a single history file (a `.bak-<date>` copy of the
original is kept; delete it once you've checked the result):
```
scrub_history_file                   # ~/.bash/persistent
scrub_history_file ~/.bash_history
```

Tune it from a file in `~/.bash/modules`, for example:
```
BASH_SECRET_EXTRA_NAME_REGEX='^VAULT_ADDR$|^MYCO_'   # more names to redact
BASH_SECRET_EXTRA_VALUE_REGEX='myco_[A-Za-z0-9]{32}' # more token formats
BASH_REDACT_SHELL_HISTORY=0   # only redact ~/.bash/persistent
BASH_REDACT_HISTORY=0         # turn redaction off
```
See the top of `bash/secrets` for every option.

### Prompt
The user/host block is colored by operating system, roughly matching each
logo: Ubuntu orange, Debian crimson, Red Hat (and Rocky/Alma/CentOS) red,
Fedora blue, AIX green, macOS silver, anything else grey. Derivatives such as
Mint or Pop!_OS use their parent's color. Root shells stay dark red as a
warning. To pick your own, set `BASH_HOST_COLOR` (and optionally
`BASH_HOST_TEXT_COLOR`) to a 256-color number in a module.

It also shows user, host, directory, git branch with status flags (`!` modified, `x`
deleted, `?` untracked, `+` new file, `*` ahead, `>` renamed), the exit code
when non-zero, and the time. Set `BASH_PROMPT_GIT=0` in a module to hide git
info (useful in very large repos), `BASH_DIRCOLORS_THEME=ansi-dark` for the dark
`ls` colors, and override `host_color_codes` to color specific machines.

### Install modules
Add whatever module you want to source into your bashrc into ~/.bash/modules
and rerun bash to pick it up. Modules load before the settings above, so they
can set any of the options.
`cp ./modules/$modulename ~/.bash/modules/`

### Tests
`./tests/test_secrets.sh` runs the redaction tests; CI also runs ShellCheck.

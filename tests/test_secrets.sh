#!/usr/bin/env bash
# Tests for bash/secrets. Run: ./tests/test_secrets.sh
# shellcheck disable=SC1003,SC1091,SC2016,SC2034
set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../bash/secrets
. "$DIR/bash/secrets"

pass=0 fail=0
check()
{
    local input="$1" expected="$2" actual
    actual="$(redact_secrets "$input")"
    if [[ "$actual" == "$expected" ]]; then
        (( pass++ ))
    else
        (( fail++ ))
        printf 'FAIL\n  input:    %s\n  expected: %s\n  actual:   %s\n' "$input" "$expected" "$actual"
    fi
}

R=__REDACTED__

# Exports and assignments with secret-looking names
check 'export GITHUB_TOKEN=abc123'                 "export GITHUB_TOKEN=$R"
check 'export AWS_SECRET_ACCESS_KEY="a b c"'       "export AWS_SECRET_ACCESS_KEY=$R"
check "export DB_PASSWORD='it''s'"                 "export DB_PASSWORD=$R"
check 'export DB_PASSWORD=$'"'"'a\'"'"'b'"'"' x'   "export DB_PASSWORD=$R x"
check 'export DB_PASS=a\ b; echo hi'               "export DB_PASS=$R; echo hi"
check 'declare -x api_key=xyz'                     "declare -x api_key=$R"
check 'export OPENAI_API_KEY=xyz && run'           "export OPENAI_API_KEY=$R && run"
check 'STRIPE_KEY=xyz ./deploy'                    "STRIPE_KEY=$R ./deploy"
check 'export A=1 MY_SECRET=2 B=3'                 "export A=1 MY_SECRET=$R B=3"
check 'export CLIENT_SECRET="x"y'"'"'z'"'"' next'  "export CLIENT_SECRET=$R next"
check 'TOKEN+=more'                                "TOKEN+=$R"
check 'export DATABASE_URL=postgres://u:p@h/db'    "export DATABASE_URL=$R"
check 'mytool --api-key=abc --verbose'             "mytool --api-key=$R --verbose"
check 'mytool --password="p w" -x'                 "mytool --password=$R -x"
check '(export AUTH_TOKEN=abc)'                    "(export AUTH_TOKEN=$R)"
check 'export MY_TOKEN=$(pass show x) && go'       "export MY_TOKEN=$R && go"
check 'export MY_TOKEN="$(cat f)" ${X}'            "export MY_TOKEN=$R \${X}"
check 'export MY_TOKEN=${A:-b}c d'                 "export MY_TOKEN=$R d"

# Things that must not be redacted
check 'export PATH=$PATH:/opt/bin'                 'export PATH=$PATH:/opt/bin'
check 'export EDITOR=vim'                          'export EDITOR=vim'
check 'export SSH_AUTH_SOCK=/tmp/agent'            'export SSH_AUTH_SOCK=/tmp/agent'
check 'export GOOGLE_TOKEN_FILE=~/t.json'          'export GOOGLE_TOKEN_FILE=~/t.json'
check 'export KEYMAP=us'                           'export KEYMAP=us'
check 'export MONKEY=banana'                       'export MONKEY=banana'
check 'cd /tmp && ls -la'                          'cd /tmp && ls -la'
check '[[ $a == b ]] && echo ok'                   '[[ $a == b ]] && echo ok'
check 'git commit -m "token=abc"'                  'git commit -m "token=abc"'
check 'export TOKEN='                              'export TOKEN='

# Secret-shaped values anywhere
check 'git clone https://ghp_abcdefghijklmnopqrstuvwxyz0123456789@github.com/x/y' \
      "git clone https://$R@github.com/x/y"
check 'curl -H "Authorization: Bearer eyJhbGciOi.abc.def" https://api' \
      "curl -H \"Authorization: Bearer $R\" https://api"
check 'psql postgres://admin:hunter2@db:5432/app'  "psql postgres://admin:$R@db:5432/app"
check 'aws configure set aws_access_key_id AKIAABCDEFGHIJKLMNOP' \
      "aws configure set aws_access_key_id $R"
check 'echo sk-ant-api03-abcdefghijklmnopqrstuvwxyz' "echo $R"
check 'echo https://example.com/path'              'echo https://example.com/path'

# Configuration hooks
BASH_SECRET_EXTRA_NAME_REGEX='^VAULT_ADDR$'
check 'export VAULT_ADDR=https://vault'            "export VAULT_ADDR=$R"
BASH_SECRET_EXTRA_NAME_REGEX=''
BASH_SECRET_EXTRA_VALUE_REGEX='myco_[a-z0-9]{8}'
check 'run myco_abcd1234 now'                      "run $R now"
BASH_SECRET_EXTRA_VALUE_REGEX='__REDACTED__'
check 'export X_TOKEN=1'                           "export X_TOKEN=$R"
BASH_SECRET_EXTRA_VALUE_REGEX=''

# scrub_history_file
tmp="$(mktemp -d)"
printf '%s\n' '2026-01-01 -- 1  export GH_TOKEN=abc' '2026-01-01 -- 2  ls' > "$tmp/persistent"
scrub_history_file "$tmp/persistent" >/dev/null
if [[ "$(cat "$tmp/persistent")" == "$(printf '%s\n' "2026-01-01 -- 1  export GH_TOKEN=$R" '2026-01-01 -- 2  ls')" ]] \
   && ls "$tmp"/persistent.bak-* >/dev/null 2>&1; then
    (( pass++ ))
else
    (( fail++ )); echo "FAIL scrub_history_file"; cat "$tmp/persistent"
fi
rm -rf "$tmp"

# merge_history_files: sorted, deduplicated, multi-line entries kept whole
tmp="$(mktemp -d)"
printf '%s\n' '2025-01-03.00:00:00 --  3  for i in 1; do' '  echo $i' 'done' '2025-01-01.00:00:00 --  1  a' > "$tmp/one"
printf '%s\n' '2025-01-02.00:00:00 --  2  b' '2025-01-01.00:00:00 --  1  a' > "$tmp/two"
merge_history_files "$tmp/out" "$tmp/one" "$tmp/two" "$tmp/missing"
expected="$(printf '%s\n' '2025-01-01.00:00:00 --  1  a' '2025-01-02.00:00:00 --  2  b' '2025-01-03.00:00:00 --  3  for i in 1; do' '  echo $i' 'done')"
if [[ "$(cat "$tmp/out")" == "$expected" ]]; then
    (( pass++ ))
else
    (( fail++ )); echo "FAIL merge_history_files"; cat "$tmp/out"
fi
rm -rf "$tmp"

echo "$pass passed, $fail failed"
(( fail == 0 ))

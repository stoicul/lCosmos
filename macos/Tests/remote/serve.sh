#!/bin/bash
# Starts an SSH server on this Mac that looks like a Windows server, for the "Over SSH" tests. Meant for CI:
# with PCOSMOS_TEST_ADD_ACCOUNT=1 it also adds a temporary account, to test signing in with a password.
# Prints the environment variables the tests need.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
# Not in $TMPDIR, which other accounts cannot enter.
dir="$(mktemp -d /tmp/pcosmos.XXXXXX)/fake-server"
mkdir -p "$dir/bin" "$dir/web"
cp "$here"/bin/* "$dir/bin/"
chmod 755 "$(dirname "$dir")" "$dir" "$dir/bin" "$dir"/bin/*
echo "hello from the server" > "$dir/web/index.html"

secret="$(openssl rand -hex 12)"
ssh-keygen -q -t ed25519 -N "" -f "$dir/host_key"
ssh-keygen -q -t ed25519 -N "$secret" -f "$dir/key"
cp "$dir/key.pub" "$dir/authorized_keys"
port=2222 web=8099

cat > "$dir/sshd_config" <<CONF
Port $port
ListenAddress 127.0.0.1
HostKey $dir/host_key
PidFile $dir/sshd.pid
AuthorizedKeysFile $dir/authorized_keys
StrictModes no
UsePAM yes
PasswordAuthentication yes
KbdInteractiveAuthentication yes
SetEnv PATH=$dir/bin:/usr/bin:/bin PCOSMOS_TEST_WEB_PORT=$web
CONF

sudo /usr/sbin/sshd -f "$dir/sshd_config" -E "$dir/sshd.log"
nohup python3 -m http.server "$web" --bind 127.0.0.1 --directory "$dir/web" > /dev/null 2>&1 &

if [ "${PCOSMOS_TEST_ADD_ACCOUNT:-0}" = "1" ]; then
    account_secret="$(openssl rand -hex 12)"
    sudo sysadminctl -addUser pcosmostest -password "$account_secret" -home /tmp/pcosmostest >&2
    # Macs with Remote Login limited to some accounts keep the list in this group.
    sudo dseditgroup -o edit -a pcosmostest -t user com.apple.access_ssh >&2 || true
    sudo mkdir -p /tmp/pcosmostest && sudo chown pcosmostest /tmp/pcosmostest
    echo "PCOSMOS_TEST_ACCOUNT=pcosmostest"
    echo "PCOSMOS_TEST_ACCOUNT_SECRET=$account_secret"
fi
echo "PCOSMOS_TEST_SSH_PORT=$port"
echo "PCOSMOS_TEST_SSH_KEY=$dir/key"
echo "PCOSMOS_TEST_SSH_SECRET=$secret"
echo "PCOSMOS_TEST_KNOWN_HOSTS=$dir/known_hosts"
echo "PCOSMOS_TEST_WEB_PORT=$web"
echo "PCOSMOS_TEST_LOG=$dir/sshd.log"

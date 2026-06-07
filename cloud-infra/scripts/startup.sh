#!/bin/bash
set -euxo pipefail

exec > >(tee -a /var/log/hello-world-startup.log) 2>&1

export DEBIAN_FRONTEND=noninteractive
export HOME=/root
export NVM_DIR="$HOME/.nvm"

install -d -m 0755 /etc/profile.d
cat >/etc/profile.d/codex-env.sh <<'CODEX_ENV'
# Managed by Terraform startup metadata. Do not put secrets here.
__SYSTEM_ENVIRONMENT_EXPORTS__
CODEX_ENV
chmod 0644 /etc/profile.d/codex-env.sh
if ! grep -qxF '. /etc/profile.d/codex-env.sh' /etc/bash.bashrc; then
  printf '\n. /etc/profile.d/codex-env.sh\n' >>/etc/bash.bashrc
fi
. /etc/profile.d/codex-env.sh

apt-get update
apt-get install -y ca-certificates curl gawk python3 python3-venv tmux git bubblewrap nginx

# The boot image already includes NVIDIA/CUDA tooling. Log what is available.
command -v nvidia-smi || true
nvidia-smi || true
command -v nvcc || true
nvcc --version || true

NVITOP_VENV="/opt/nvitop"
if [ ! -x "$NVITOP_VENV/bin/nvitop" ]; then
  python3 -m venv "$NVITOP_VENV"
  "$NVITOP_VENV/bin/pip" install --upgrade pip setuptools wheel
  "$NVITOP_VENV/bin/pip" install --upgrade nvitop
fi
chmod -R a+rX "$NVITOP_VENV"
ln -sf "$NVITOP_VENV/bin/nvitop" /usr/local/bin/nvitop
nvitop --version

if ! command -v ollama >/dev/null 2>&1; then
  curl -fsSL https://ollama.com/install.sh | sh
fi
systemctl enable --now ollama || true
ollama --version

# Download and install nvm.
if [ ! -s "$NVM_DIR/nvm.sh" ]; then
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.4/install.sh | bash
fi

# In lieu of restarting the shell.
\. "$HOME/.nvm/nvm.sh"

# Download and install Node.js.
nvm install 24
nvm alias default 24

# Verify the Node.js version.
node -v

NODE_VERSION="$(nvm version 24)"
NODE_BIN="$NVM_DIR/versions/node/$NODE_VERSION/bin"
ln -sf "$NODE_BIN/node" /usr/local/bin/node
ln -sf "$NODE_BIN/npm" /usr/local/bin/npm
ln -sf "$NODE_BIN/npx" /usr/local/bin/npx

install -d -m 0755 /opt/codex /usr/local/bin
if ! curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_HOME=/opt/codex CODEX_INSTALL_DIR=/usr/local/bin CODEX_NON_INTERACTIVE=1 sh; then
  npm install -g @openai/codex
  ln -sf "$NODE_BIN/codex" /usr/local/bin/codex
fi
chmod -R a+rX /opt/codex

command -v codex
codex --version

cat >/var/www/html/index.html <<HTML
<!doctype html>
<html>
  <head><title>Hello from GCP</title></head>
  <body>
    <h1>Hello world from Terraform on GCP</h1>
    <p>tmux, git, bubblewrap, nvitop $(nvitop --version 2>&1), Ollama $(ollama --version 2>&1), preinstalled NVIDIA/CUDA tooling, Node $(node -v), and Codex $(codex --version 2>&1) are available.</p>
  </body>
</html>
HTML

systemctl enable --now nginx

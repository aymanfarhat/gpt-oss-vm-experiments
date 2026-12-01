#!/bin/bash
set -euxo pipefail

exec > >(tee -a /var/log/codex-startup.log) 2>&1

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
apt-get install -y ca-certificates curl gawk gnupg python3 python3-venv tmux git bubblewrap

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

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
. /etc/os-release
printf 'deb [arch=%s signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu %s stable\n' "$(dpkg --print-architecture)" "$VERSION_CODENAME" >/etc/apt/sources.list.d/docker.list

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker

curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | gpg --batch --yes --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
curl -fsSL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list |
  sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' >/etc/apt/sources.list.d/nvidia-container-toolkit.list

apt-get update
apt-cache policy nvidia-container-toolkit nvidia-container-toolkit-base libnvidia-container-tools libnvidia-container1 || true
apt-mark unhold nvidia-container-toolkit nvidia-container-toolkit-base libnvidia-container-tools libnvidia-container1 || true
NVIDIA_CONTAINER_TOOLKIT_VERSION="$(apt-cache policy nvidia-container-toolkit | awk '/Candidate:/ {print $2}')"
if [ -z "$NVIDIA_CONTAINER_TOOLKIT_VERSION" ] || [ "$NVIDIA_CONTAINER_TOOLKIT_VERSION" = "(none)" ]; then
  echo "No nvidia-container-toolkit candidate package found."
  exit 1
fi
apt-get install -y --allow-change-held-packages --allow-downgrades \
  "nvidia-container-toolkit=$NVIDIA_CONTAINER_TOOLKIT_VERSION" \
  "nvidia-container-toolkit-base=$NVIDIA_CONTAINER_TOOLKIT_VERSION" \
  "libnvidia-container-tools=$NVIDIA_CONTAINER_TOOLKIT_VERSION" \
  "libnvidia-container1=$NVIDIA_CONTAINER_TOOLKIT_VERSION"
nvidia-ctk runtime configure --runtime=docker
systemctl restart docker
docker run --rm --gpus all ubuntu nvidia-smi

install -d -m 0755 /opt/vllm /models/huggingface
cat >/opt/vllm/.env <<'VLLM_ENV'
__VLLM_ENV_FILE__
VLLM_ENV
chmod 0600 /opt/vllm/.env

cat >/opt/vllm/compose.yaml <<'VLLM_COMPOSE'
__VLLM_COMPOSE_YAML__
VLLM_COMPOSE
chmod 0644 /opt/vllm/compose.yaml

cat >/etc/systemd/system/vllm.service <<'SYSTEMD'
[Unit]
Description=vLLM OpenAI-compatible inference server
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=/opt/vllm
ExecStart=/usr/bin/docker compose --env-file /opt/vllm/.env -f /opt/vllm/compose.yaml up
ExecStop=/usr/bin/docker compose --env-file /opt/vllm/.env -f /opt/vllm/compose.yaml down
Restart=always
RestartSec=10
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
SYSTEMD

docker compose --env-file /opt/vllm/.env -f /opt/vllm/compose.yaml config >/dev/null
systemctl daemon-reload
systemctl enable --now vllm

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

docker --version
docker compose version
VLLM_PORT="$(awk -F= '$1 == "VLLM_PORT" {print $2}' /opt/vllm/.env)"
for attempt in $(seq 1 240); do
  if curl -fsS "http://127.0.0.1:${VLLM_PORT}/v1/models" >/tmp/vllm-models.json; then
    cat /tmp/vllm-models.json
    break
  fi

  if [ $((attempt % 10)) -eq 0 ]; then
    systemctl is-active vllm || true
    docker ps -a --filter name=vllm || true
    docker compose --env-file /opt/vllm/.env -f /opt/vllm/compose.yaml logs --tail=40 vllm || true
  fi

  if [ "$attempt" -eq 240 ]; then
    systemctl status --no-pager vllm || true
    docker compose --env-file /opt/vllm/.env -f /opt/vllm/compose.yaml logs --tail=100 vllm || true
    exit 1
  fi

  sleep 30
done
systemctl --no-pager status vllm || true

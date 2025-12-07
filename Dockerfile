FROM --platform=$BUILDPLATFORM rust:1.91.1-bookworm AS maa-cli

RUN <<EOF
#!/bin/bash

set -e

apt-get update
apt-get install -y --no-install-recommends \
    git libssl-dev

git clone --depth 1 --branch v5.28.4 --single-branch --recurse-submodules \
    https://github.com/MaaAssistantArknights/MaaAssistantArknights.git

cd MaaAssistantArknights/src/maa-cli
cargo build --release --locked --package maa-cli --features core_installer

mkdir /maa-cli
mv target/$CARGO_BUILD_TARGET/release/maa /maa-cli/
EOF

FROM --platform=$BUILDPLATFORM python:3.7.17-bookworm AS builder

WORKDIR /app

RUN <<EOF
#!/bin/bash

set -e

# 更新软件并安装基础工具
apt-get update
apt-get install -y --no-install-recommends \
	ca-certificates build-essential git pkg-config \
	wget curl gnupg \
	adb libgomp1 \
	openssh-client

# pyAV 10.0.0 需要限制 ffmpeg<=5
apt-get install -y --no-install-recommends \
    libavformat59 libavcodec59 libavdevice59 \
    libavutil57 libswscale6 libswresample4 libavfilter8 \
    libavformat-dev libavcodec-dev libavdevice-dev \
    libavutil-dev libswscale-dev libswresample-dev libavfilter-dev
    
# pyAV 10.0.0 需要限制 cython<3.0
# https://github.com/PyAV-Org/PyAV/issues/1140#issuecomment-1751466899
echo "cython<3.0" >> /tmp/constraint.txt
export PIP_CONSTRAINT=/tmp/constraint.txt

# 安装 pyAV
# 必须单独安装，和 requirements.txt 一起安装会报错。
pip install --no-cache-dir av==10.0.0

# 安装 AzurLaneAutoScript 其他依赖
wget -O /tmp/requirements.txt https://github.com/LmeSzinc/AzurLaneAutoScript/raw/refs/heads/master/deploy/docker/requirements.txt
sed -i 's/^numpy.*$/numpy==1.19.5/' /tmp/requirements.txt
sed -i 's/^scipy.*$/scipy==1.7.3/' /tmp/requirements.txt
grep -v '^av==' /tmp/requirements.txt > /tmp/requirements_no_av.txt
pip install --no-cache-dir -r /tmp/requirements_no_av.txt

git clone clone --depth 1 --branch master --single-branch \
    https://github.com/LmeSzinc/AzurLaneAutoScript
EOF

FROM --platform=$BUILDPLATFORM python:3.7.17-slim-bookworm

ENV TZ=Asia/Shanghai

RUN <<EOF
#!/bin/bash

set -e

apt-get update

# https://github.com/LmeSzinc/AzurLaneAutoScript/blob/master/deploy/docker/Dockerfile
apt-get install -y  --no-install-recommends \
    ca-certificates git adb libgomp1 openssh-client
git config --global --add safe.directory '*'

# pyAV 10.0.0 需要 ffmpeg 5
apt-get install -y --no-install-recommends \
    libavformat59 libavcodec59 libavdevice59 \
    libavutil57 libswscale6 libswresample4 libavfilter8

# Apt-Get 清理
apt-get clean
rm -rf /var/lib/apt/lists/*
EOF

COPY --link --from=maa-cli /maa-cli/. /maa-cli/
COPY --link --from=builder /usr/local /usr/local
COPY --link --from=builder /app/AzurLaneAutoScript /app

WORKDIR /app

CMD ["python", "gui.py"]

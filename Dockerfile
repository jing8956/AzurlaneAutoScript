FROM --platform=$BUILDPLATFORM rust:1.91.1-slim-bookworm AS maa
ARG TARGETPLATFORM
ARG BUILDPLATFORM

RUN <<EOF
#!/bin/bash

set -e

echo "I am running on $BUILDPLATFORM, building for $TARGETPLATFORM"

if [[ "$TARGETPLATFORM" == "linux/amd64" ]]; then
    MAA_ARCH="x64"
elif [[ "$TARGETPLATFORM" == "linux/arm64" ]]; then
    MAA_ARCH="arm64"
else
    exit 1
fi

echo "The MAA_ARCH is '$MAA_ARCH'"

apt-get update
apt-get install -y --no-install-recommends \
    git cmake python

git clone --depth 1 --branch v5.28.4 --single-branch --recurse-submodules \
    https://github.com/MaaAssistantArknights/MaaAssistantArknights.git
	
cd MaaAssistantArknights

python tools/maadeps-download.py $MAA_ARCH-linux

mkdir -p build
cmake -B build \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DINSTALL_RESOURCE=ON \
    -DINSTALL_PYTHON=ON \
    -DCMAKE_TOOLCHAIN_FILE=src/MaaUtils/MaaDeps/cmake/maa-$MAA_ARCH-linux-toolchain.cmake
cmake --build build --config RelWithDebInfo --parallel 2

mkdir /maa
mkdir -p install
cmake --install build --prefix install --config RelWithDebInfo

mv install/* /maa/

# Build CLI
cd src/maa-cli
cargo build --release --locked --package maa-cli --features vendored-openssl
mv target/$CARGO_BUILD_TARGET/release/maa /maa/

apt-get clean && rm -rf /var/lib/apt/lists/*
EOF

FROM --platform=$BUILDPLATFORM python:3.7.17-slim-bookworm

ENV TZ=Asia/Shanghai

# 定义 AzurLaneAutoScript 目录
WORKDIR /app/AzurLaneAutoScript

COPY --link --from=maa /maa/. /maa/

RUN <<EOF
#!/bin/bash

set -e

# 更新软件并安装基础工具
apt-get update
apt-get install -y --no-install-recommends \
	build-essential git pkg-config \
	wget curl gnupg \
	adb libgomp1 \
	openssh-client

# 下载 AzurLaneAutoScript 依赖
wget -O /tmp/requirements.txt https://github.com/LmeSzinc/AzurLaneAutoScript/raw/refs/heads/master/deploy/docker/requirements.txt
sed -i 's/^numpy.*$/numpy==1.19.5/' /tmp/requirements.txt
sed -i 's/^scipy.*$/scipy==1.7.3/' /tmp/requirements.txt

# pyAv 10.0.0 需要限制 ffmpeg<=5
apt-get install -y --no-install-recommends \
    libavformat-dev libavcodec-dev libavdevice-dev \
    libavutil-dev libswscale-dev libswresample-dev libavfilter-dev

# pyAv 10.0.0 需要限制 cython<3.0
# https://github.com/PyAV-Org/PyAV/issues/1140#issuecomment-1751466899
echo "cython<3.0" >> /tmp/constraint.txt
export PIP_CONSTRAINT=/tmp/constraint.txt
pip install av==10.0.0

# 安装 AzurLaneAutoScript 依赖
grep -v '^av==' /tmp/requirements.txt > /tmp/requirements_no_av.txt
pip install --no-cache-dir -r /tmp/requirements_no_av.txt

# pip 清理
rm /tmp/requirements.txt
rm /tmp/constraint.txt
rm /tmp/requirements_no_av.txt
rm -r ~/.cache/pip

# Apt-Get 清理
# apt-get dist-clean
apt-get clean && rm -rf /var/lib/apt/lists/*
EOF

# 复制文件
COPY --link start_alas.sh /start_alas.sh

# 准备容器启动脚本
RUN chmod +x /start_alas.sh

CMD ["/bin/bash", "-c", "/start_alas.sh"]
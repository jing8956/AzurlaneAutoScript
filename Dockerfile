FROM --platform=$BUILDPLATFORM debian:bookworm AS maa-cli

RUN <<EOF
#!/bin/bash

set -e

apt-get update
apt-get install -y --no-install-recommends \
    ca-certificates git wget build-essential

wget https://packages.microsoft.com/config/debian/12/packages-microsoft-prod.deb \
    -O packages-microsoft-prod.deb
dpkg -i packages-microsoft-prod.deb
rm packages-microsoft-prod.deb

apt-get update
apt-get install -y --no-install-recommends dotnet-sdk-10.0

git clone --depth 1 --branch main --single-branch --recurse-submodules \
    https://jing8956.visualstudio.com/CLI%20Proxy/_git/CLI%20Proxy%20Client src

cd src
dotnet publish -c Release -o publish \
    -p:PublishReadyToRun=true

mkdir /maa-cli
mv publish/CliProxy.Client /maa-cli/maa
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
EOF

FROM --platform=$BUILDPLATFORM python:3.7.17-slim-bookworm

ENV TZ=Asia/Shanghai
EXPOSE 22267

RUN <<EOF
#!/bin/bash

set -e

apt-get update

# https://learn.microsoft.com/en-us/dotnet/core/install/linux-debian?tabs=dotnet10#12x
apt-get install -y --no-install-recommends \
    libc6 libgcc-s1 libgssapi-krb5-2 libicu72 libssl3 libstdc++6 zlib1g

# https://github.com/LmeSzinc/AzurLaneAutoScript/blob/master/deploy/docker/Dockerfile
apt-get install -y --no-install-recommends \
    ca-certificates git adb libgomp1 openssh-client

# pyAV 10.0.0 需要 ffmpeg 5
apt-get install -y --no-install-recommends \
    libavformat59 libavcodec59 libavdevice59 \
    libavutil57 libswscale6 libswresample4 libavfilter8

# start_alas.sh 需要 curl
apt-get install -y --no-install-recommends curl

# Apt-Get 清理
apt-get clean
rm -rf /var/lib/apt/lists/*
EOF

COPY --link --from=maa-cli /maa-cli/. /maa-cli/
COPY --link --from=builder /usr/local /usr/local
COPY --link --chmod=755 /start_alas.sh /start_alas.sh

CMD ["/bin/bash", "-c", "/start_alas.sh"]

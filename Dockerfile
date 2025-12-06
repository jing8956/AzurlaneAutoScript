# FROM --platform=$BUILDPLATFORM docker.io/jing8956/ffmpeg:6.0.1-slim-trixie AS ffmpeg
FROM --platform=$BUILDPLATFORM docker.io/jing8956/python:3.7.17-slim-trixie

ENV TZ=Asia/Shanghai

# 定义 AzurLaneAutoScript 目录
WORKDIR /app/AzurLaneAutoScript

# pyAV 需要限制 ffmpeg dev 库最高为 6
# COPY --from=ffmpeg $HOME/bin /bin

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
    autoconf automake build-essential cmake git-core libass-dev \
    libfreetype6-dev libgnutls28-dev libmp3lame-dev libtool \
    libvorbis-dev pkg-config texinfo wget yasm zlib1g-dev \
    libunistring-dev libx264-dev

wget -O ffmpeg-5.0.3.tar.gz https://ffmpeg.org/releases/ffmpeg-5.0.3.tar.gz
tar -xzvf ffmpeg-5.0.3.tar.gz
rm ffmpeg-5.0.3.tar.gz
cd ffmpeg-5.0.3
./configure --prefix=/usr/local \
    --enable-gpl --enable-libass --enable-libfreetype \
    --enable-libmp3lame --enable-libvorbis --enable-libx264 \
    --enable-nonfree --enable-shared --disable-static
make -j$(nproc)
make install
cd ..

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
apt-get dist-clean
EOF

# 复制文件
COPY --link start_alas.sh /start_alas.sh

# 准备容器启动脚本
RUN chmod +x /start_alas.sh

CMD ["/bin/bash", "-c", "/start_alas.sh"]
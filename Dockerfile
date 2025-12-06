FROM arm64v8/ubuntu:24.04

ENV TZ=Asia/Shanghai

# 定义 AzurLaneAutoScript 目录
WORKDIR /app/AzurLaneAutoScript

# 设置环境变量，避免交互式安装
ENV DEBIAN_FRONTEND=noninteractive

# Add conda to PATH
ENV PATH="/opt/conda/bin:${PATH}"

RUN <<EOF
#!/bin/bash

# 更新软件并安装基础工具
apt-get update
apt-get install -y --no-install-recommends \
	software-properties-common build-essential \
	wget curl git gnupg adb libgomp1 \
	openssh-client

# 添加 deadsnakes PPA 来安装 Python 3.7
add-apt-repository ppa:deadsnakes/ppa

# 安装 Python 3.7
apt-get install -y --no-install-recommends \
    python3.7 python3.7-dev python3.7-venv python3-pip \
    pkg-config

# 创建 Python 3.7 的符号链接
update-alternatives --install /usr/local/bin/python3 python3 /usr/bin/python3.7 1
update-alternatives --install /usr/local/bin/python python /usr/bin/python3.7 1

# 下载 AzurLaneAutoScript 依赖
wget -O /tmp/requirements.txt https://github.com/LmeSzinc/AzurLaneAutoScript/raw/refs/heads/master/deploy/docker/requirements.txt
sed -i 's/^numpy.*$/numpy==1.19.5/' /tmp/requirements.txt
sed -i 's/^scipy.*$/scipy==1.7.3/' /tmp/requirements.txt

# 安装 AzurLaneAutoScript 依赖
# Install other pip dependencies (skip av)
grep -v '^av==' /tmp/requirements.txt > /tmp/requirements_no_av.txt
pip install --no-cache-dir -r /tmp/requirements_no_av.txt 

# 单独安装 pyAV
# pyAV 依赖的 ffmpeg 库
# https://pyav.org/docs/stable/overview/installation.html#bring-your-own-ffmpeg
apt-get install -y --no-install-recommends \
    libavcodec-dev libavdevice-dev libavfilter-dev \
	libavformat-dev libavutil-dev libswresample-dev libswscale-dev
# Install PyAV according to requirements.txt
AV_VERSION=$(grep -E '^av==' /tmp/requirements.txt | cut -d '=' -f 3)
echo "Installing av == $AV_VERSION"
pip install --no-cache-dir av==$AV_VERSION --no-binary av

rm /tmp/requirements.txt /tmp/requirements_no_av.txt
rm -r ~/.cache/pip

# Apt-Get 清理
apt-get clean
rm -rf /var/lib/apt/lists/
EOF

# 复制文件
COPY --link start_alas.sh /start_alas.sh

# 准备容器启动脚本
RUN chmod +x /start_alas.sh

CMD ["/bin/bash", "-c", "/start_alas.sh"]
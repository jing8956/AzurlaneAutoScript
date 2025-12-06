FROM docker.io/jing8956/python:3.7.17-slim-trixie

ENV TZ=Asia/Shanghai

# 定义 AzurLaneAutoScript 目录
WORKDIR /app/AzurLaneAutoScript

# 设置环境变量，避免交互式安装
ENV DEBIAN_FRONTEND=noninteractive

# Add conda to PATH
ENV PATH="/opt/conda/bin:${PATH}"

RUN <<EOF
#!/bin/bash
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
apt-get install -y --no-install-recommends ffmpeg
# apt-get install -y --no-install-recommends \
#     libavcodec-dev libavdevice-dev libavfilter-dev \
#     libavformat-dev libavutil-dev libswresample-dev libswscale-dev

# Install PyAV according to requirements.txt
AV_VERSION=$(grep -E '^av==' /tmp/requirements.txt | cut -d '=' -f 3)
echo "Installing av == $AV_VERSION"
pip install --no-cache-dir av==$AV_VERSION --no-binary av

rm /tmp/requirements.txt /tmp/requirements_no_av.txt
rm -r ~/.cache/pip

# Apt-Get 清理
apt-get dist-clean
EOF

# 复制文件
COPY --link start_alas.sh /start_alas.sh

# 准备容器启动脚本
RUN chmod +x /start_alas.sh

CMD ["/bin/bash", "-c", "/start_alas.sh"]
# Blank Ubuntu 24.04 + asciinema: the whole install is played during the recording.
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive HOME=/root LANG=C.UTF-8 LC_ALL=C.UTF-8 TERM=xterm-256color
RUN apt-get update && apt-get install -y --no-install-recommends asciinema \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /root
COPY install_steps.sh record_install.sh /root/
RUN chmod +x /root/install_steps.sh /root/record_install.sh
CMD ["/root/record_install.sh"]

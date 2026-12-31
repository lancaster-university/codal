# Environment to build targets using the XTENSA_GCC toolchain config.
# The toolchain tarball used below is an x86_64 Linux build, and Ubuntu 22.04
# is the last LTS release with Python 2 packages
FROM --platform=linux/amd64 ubuntu:22.04

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates cmake curl git ninja-build python-pip python2 python3 && \
    rm -rf /var/lib/apt/lists/*

# The codal-huzzah target post-process step runs utils/esptool.py (v1.2) with
# `python` and it needs Python 2 with pyserial. build.py is run with `python3`.
RUN python2 -m pip install --no-cache-dir pyserial==3.5 && \
    ln -s /usr/bin/python2 /usr/local/bin/python

# xtensa-lx106-elf-gcc 4.8.5, as built by Espressif
RUN curl -fsSL https://dl.espressif.com/dl/xtensa-lx106-elf-linux64-1.22.0-88-gde0bdc1-4.8.5.tar.gz | tar xz -C /opt
ENV PATH="/opt/xtensa-lx106-elf/bin:${PATH}"
ARG SYSROOT=/opt/xtensa-lx106-elf/xtensa-lx106-elf/sysroot

# The codal-huzzah target expects what https://github.com/pfalcon/esp-open-sdk
# installs in the compiler sysroot. We are not using its Makefile, as it
# downloads the SDK from links in Espressif's forum, uising GitHub links instead.

# The ESP8266 non-OS SDK. v2.0.0 was the esp-open-sdk default when the target
# was written, and codal-esp8266 doesn't compile with newer versions.
RUN mkdir /opt/sdk && \
    curl -fsSL https://github.com/espressif/ESP8266_NONOS_SDK/archive/refs/tags/v2.0.0.tar.gz | tar xz -C /opt/sdk --strip-components=1 && \
    cp -R /opt/sdk/include/. "${SYSROOT}/usr/include/" && \
    cp /opt/sdk/lib/*.a "${SYSROOT}/usr/lib/" && \
    rm -rf /opt/sdk

# esp-open-sdk builds from source libhal.a. Just get it from Espressif's RTOS SDK v3.4.
RUN curl -fsSL -o "${SYSROOT}/usr/lib/libhal.a" https://raw.githubusercontent.com/espressif/ESP8266_RTOS_SDK/89a3f254b63819035f65d9c5dcdae8864f1a6a8a/components/esp8266/lib/libhal.a

# Getting default user_rf_cal_sector_set(), which SDK needs defined by the project.
# The codal-huzzah target doesn't, as esp-open-sdk adds its own to libmain.a.
RUN curl -fsSL -o /tmp/user_rf_cal_sector_set.c https://raw.githubusercontent.com/pfalcon/esp-open-sdk/c70543e57fb18e5be0315aa217bca27d0e26d23d/user_rf_cal_sector_set.c && \
    xtensa-lx106-elf-gcc -O2 -c /tmp/user_rf_cal_sector_set.c -o /tmp/user_rf_cal_sector_set.o && \
    xtensa-lx106-elf-ar r "${SYSROOT}/usr/lib/libmain.a" /tmp/user_rf_cal_sector_set.o && \
    rm /tmp/user_rf_cal_sector_set.c /tmp/user_rf_cal_sector_set.o

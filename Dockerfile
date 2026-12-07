# Stage 1: Build native Go WAA signer daemon
FROM golang:1.27-bookworm AS signer-builder

# 解决 Render 环境下解压报错的问题
ENV TAR_OPTIONS=--no-same-owner
# 配置 Go 镜像，防止依赖下载超时
ENV GOPROXY=https://goproxy.cn,direct

WORKDIR /build
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    xz-utils \
    build-essential \
    file \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL https://ziglang.org/download/0.17.1/zig-$(uname -m)-linux-0.17.1.tar.xz | tar -xJ -C /opt \
    && mv /opt/zig-* /opt/zig \
    && ln -s /opt/zig/zig /usr/local/bin/zig

COPY waa-signer/ waa-signer/
WORKDIR /build/waa-signer
RUN chmod +x build.sh && ./build.sh

# Stage 2: Runtime Python environment
FROM python:3.11-slim-bookworm

# Set environment variables
ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    AISTUDIO_DATA_DIR=/app/data \
    AISTUDIO_CONFIG_FILE=/app/data/config.yaml

# Install minimal system dependencies for HTTPS and healthchecks
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies (使用清华源加速)
RUN pip install --no-cache-dir -i https://pypi.tuna.tsinghua.edu.cn/simple -r requirements.txt

# Copy application code and default configuration template
# Copy precompiled native WAA signer service from builder stage
COPY --from=signer-builder /build/waa-signer/bin/waa-signer /app/waa-signer/bin/waa-signer
RUN chmod +x /app/waa-signer/bin/waa-signer

# Copy application code and default configuration template
COPY src/ src/
COPY main.py .
COPY config.yaml /app/defaults/config.yaml
COPY config.yaml /app/config.yaml
COPY docker-entrypoint.sh /app/docker-entrypoint.sh

# =========================================================
# 【终极绝招】强行把 Cookie 写进配置文件，防止重启丢失！
# ⚠️ 请把你真实的 Cookie 替换掉下面中文的部分（保留单引号）
# =========================================================
RUN echo "accounts:" >> /app/config.yaml && \
    echo "  - id: 'account1'" >> /app/config.yaml && \
    echo "    cookies: 'SAPISID=AFPge_OPsHbHyWQx/A9h4vYoMWpFYs1ls2;__Secure-3PAPISID=AFPge_OPsHbHyWQx/A9h4vYoMWpFYs1ls2;_ga_RJSPDF5Y0Q=GS2.1.s1796314598$o31$g1$t1796316879$j60$l0$h0;_gcl_au=1.1.1646288034.1796054955.1605885545.1796314599.1796315840.1407645914.1796308672.1796316711;NID=CosDCAESvQIBM9Agl1m1VtZYwrx9mECx9ODPC6ij9gpP0MEpJa4ueaOyTA9ZYHB_9MNmxC1_q4r9ztRovFPwhoAbmmNUM9Ts4ut1UJFeNAzOCjepv-Ata384eD6iMwPmQCMndNCLPhP6xbj4KNIKdgbJ0XWuwYfzEUVjsdATPWzufeGuyr4h7AJ6TX513iYHGWSs8EBPOEk2jf60kWcH5A_vNaFTGiLzVLRiu3WhKBb5vawXBaLWDOP5NfIMsO0qZ3XW0mKaRmNI-451VWZPu4RWPVcpdHCa-Pr5ltuxS5Ip7Iy6RsBtj7pabDFIf0wEqRvCf6R1aFIxmEzvxjCunFlHJdGBnVWm84U_F2luz1z_Rcb8Xb8moi_truqcYd6RL8dQJNuA66Su504Kj4YC076cUoW-40qSnqF7c8Oe2n2tBzAFyygBMkUBcEpCz4h5tbctYwivhUQMW78dg1Vrkew-8e1N7N6zIrqsFo-ByB5QWVeDqb7M433zEbB0nAkAuhGr8V1x7Dfmaala5wE;APISID=6--qOmQr3qm89k8V/AZdiu3Ap56HkS2ewK;__Secure-1PAPISID=AFPge_OPsHbHyWQx/A9h4vYoMWpFYs1ls2;__Secure-3PSID=g.a000FQl9X4RUDqTl3rz4DSa3Xdhxvb-HPetLXfkyxtLYF_x7LKbehzSiCK8awG4TzG_yq_9VSwACgYKAQoSARISFQHGX2MivA5H-XT62dzFqS_27kDB4BoVAUF8yKpnPKwi_dbUj7Ld1comNkyv0076;__Secure-1PSID=g.a000FQl9X4RUDqTl3rz4DSa3Xdhxvb-HPetLXfkyxtLYF_x7LKbeS3pyNUbrak7LNpJER7ZIogACgYKATISARISFQHGX2MipcGHYH01ZFrk69qNj_TU8RoVAUF8yKq_-IMxVbmEKfXnPiOVQK8r0076;__Secure-1PSIDCC=APD_SKHgYqR6Tn-TaNRJs2afP54kiSrxI6KmoaTrMxHmMJqzayKp8pHtLagmDVDQ_8tedxj6K5k;__Secure-3PSIDCC=APD_SKGZiD_oADybPbiLdc6--9xSD6lvVUJWLihc1FgaCQ-nOf9ucAACJ1ZJL_0W0e5tbIsufA;_ga=GA1.1.139148038.1787994078;_ga_7ZL2Y67NVH=GS2.1.s1796314598$o17$g1$t1796316879$j59$l0$h0;_ga_P1DBVKWT6V=GS2.1.s1796314598$o31$g1$t1796316879$j59$l0$h1245747753;HSID=AOWSiZTVblPND1EWw;SID=g.a000FQl9X4RUDqTl3rz4DSa3Xdhxvb-HPetLXfkyxtLYF_x7LKbegGlq5z2-uojqS2IDROxnWQACgYKAUwSARISFQHGX2Mi9b4OtSBMnQfPHRWWeStLpRoVAUF8yKq1wTn_oB_qcejDKivSzgKM0076;SIDCC=APD_SKHdhHOGXpobFZD-9xDdyDzAM4uU5Xm1KnWNpmPF4Df85Xm38R65Irb5rqRbb_hXPd1Wgik;SSID=AWKUzJDOHz2zMQvVJ'" >> /app/config.yaml && \
    echo "  - id: 'account2'" >> /app/config.yaml && \
    echo "    cookies: 'SAPISID=7IaXdKJ9wvAHE3j4/AkhUPWdCKS8xeCGR7;__Secure-3PAPISID=7IaXdKJ9wvAHE3j4/AkhUPWdCKS8xeCGR7;_ga_RJSPDF5Y0Q=GS2.1.s1796317123$o3$g1$t1796317933$j58$l0$h0;_gcl_au=1.1.673122477.1795617726.1147602404.1796317123.1796317850.1238242433.1796317123.1796317873;NID=CrgCCAES6gEBM9Agl-nXvYG81m__0YFOif_OcRJJas50NeB8-NZjlKxFJPr54i5SU89bDHA-OO1P-5-3dRsnevPggAIEwbRFwmMWtvxYus5ap1bQVMOGR3bX1yBc51Z5NzRtMTUWQokAKJHnpIpw4doNaZEKL3ygAOMJymg673DBugDUTGLQrJRadWrX0VFljxjNt-jCWQ51KcI0iQtj0S1YyhYRIzbgBDEHSYn0gMBFiXQyS_fBoG5pyJHlTrFSqM6zahNHoa8QXpsEiG1FyznK-AHCKamH23B3qnrdQZfsz6EIxeWezlJMXUzF3ntGWV8oATJFAXBKQs9cyauOq-rzz8Pus4JVEBo88YRl2ouoFEYsaAf_DZaMl5rD-PKYFEFMPzylijPo9eBLewAawip1cyQ3C3-qnssN;APISID=BAJyVwH-2Iu4eGez/AD7XNHuVZvTlZgjb4;__Secure-1PAPISID=7IaXdKJ9wvAHE3j4/AkhUPWdCKS8xeCGR7;__Secure-3PSID=g.a000FAl5-Umn3739saR50ibUmsiWhXjxOnA2UMLjA9ZAewJJ-xUvdaApqBFEimcfBUuv1GOltgACgYKAQcSARYSFQHGX2MiCxUPehQTKMg1w2KKnFkgyRoVAUF8yKqHkdspZsU-V_1K-itIeczs0076;__Secure-1PSID=g.a000FAl5-Umn3739saR50ibUmsiWhXjxOnA2UMLjA9ZAewJJ-xUv6fOn7grmo1FgWpVfS0zKYQACgYKAX8SARYSFQHGX2MiDpe_QFbtsL6_r6tH3H6AXxoVAUF8yKrlxEw5IDczDtADlmQrDuQM0076;__Secure-1PSIDCC=APD_SKFjaL7EhFpBRZ83efa4Eg_7mKwnS6kbYiPoeQMG-XCf9p99nB67O8RbiGneY-evP8wZoA;__Secure-3PSIDCC=APD_SKFAZ7DVOzlEe-L8HE08PdGR78t1qlJ6sPmTzeOL2dQwVNVgvaZziZ6EOPB-xGinmLzX6g;_ga=GA1.1.839967867.1795617726;_ga_7ZL2Y67NVH=GS2.1.s1796317125$o3$g1$t1796317933$j58$l0$h0;_ga_P1DBVKWT6V=GS2.1.s1796317125$o3$g1$t1796317933$j58$l0$h1283541235;HSID=AHFFBz2Mu3fl6xG1b;SID=g.a000FAl5-Umn3739saR50ibUmsiWhXjxOnA2UMLjA9ZAewJJ-xUvjhVJ9pEVRcoIs2PtToJzxAACgYKAecSARYSFQHGX2MiTh1p5pQhDPgF3QiO8dDxNhoVAUF8yKqNWihMbuCd4UPMM--1xv5r0076;SIDCC=APD_SKE56HqD2Jjb9de7cocwd6kBkiZwnBNnpxZBUen1OQb_S8WXLzY21TSv-gCsMX4wGqtLXw;SSID=A6JigOSI41gT5RBQF'" >> /app/config.yaml

# 同时也写进默认模板，确保万无一失
RUN echo "accounts:" >> /app/defaults/config.yaml && \
    echo "  - id: 'account1'" >> /app/defaults/config.yaml && \
    echo "    cookies: 'SAPISID=AFPge_OPsHbHyWQx/A9h4vYoMWpFYs1ls2;__Secure-3PAPISID=AFPge_OPsHbHyWQx/A9h4vYoMWpFYs1ls2;_ga_RJSPDF5Y0Q=GS2.1.s1796314598$o31$g1$t1796316879$j60$l0$h0;_gcl_au=1.1.1646288034.1796054955.1605885545.1796314599.1796315840.1407645914.1796308672.1796316711;NID=CosDCAESvQIBM9Agl1m1VtZYwrx9mECx9ODPC6ij9gpP0MEpJa4ueaOyTA9ZYHB_9MNmxC1_q4r9ztRovFPwhoAbmmNUM9Ts4ut1UJFeNAzOCjepv-Ata384eD6iMwPmQCMndNCLPhP6xbj4KNIKdgbJ0XWuwYfzEUVjsdATPWzufeGuyr4h7AJ6TX513iYHGWSs8EBPOEk2jf60kWcH5A_vNaFTGiLzVLRiu3WhKBb5vawXBaLWDOP5NfIMsO0qZ3XW0mKaRmNI-451VWZPu4RWPVcpdHCa-Pr5ltuxS5Ip7Iy6RsBtj7pabDFIf0wEqRvCf6R1aFIxmEzvxjCunFlHJdGBnVWm84U_F2luz1z_Rcb8Xb8moi_truqcYd6RL8dQJNuA66Su504Kj4YC076cUoW-40qSnqF7c8Oe2n2tBzAFyygBMkUBcEpCz4h5tbctYwivhUQMW78dg1Vrkew-8e1N7N6zIrqsFo-ByB5QWVeDqb7M433zEbB0nAkAuhGr8V1x7Dfmaala5wE;APISID=6--qOmQr3qm89k8V/AZdiu3Ap56HkS2ewK;__Secure-1PAPISID=AFPge_OPsHbHyWQx/A9h4vYoMWpFYs1ls2;__Secure-3PSID=g.a000FQl9X4RUDqTl3rz4DSa3Xdhxvb-HPetLXfkyxtLYF_x7LKbehzSiCK8awG4TzG_yq_9VSwACgYKAQoSARISFQHGX2MivA5H-XT62dzFqS_27kDB4BoVAUF8yKpnPKwi_dbUj7Ld1comNkyv0076;__Secure-1PSID=g.a000FQl9X4RUDqTl3rz4DSa3Xdhxvb-HPetLXfkyxtLYF_x7LKbeS3pyNUbrak7LNpJER7ZIogACgYKATISARISFQHGX2MipcGHYH01ZFrk69qNj_TU8RoVAUF8yKq_-IMxVbmEKfXnPiOVQK8r0076;__Secure-1PSIDCC=APD_SKHgYqR6Tn-TaNRJs2afP54kiSrxI6KmoaTrMxHmMJqzayKp8pHtLagmDVDQ_8tedxj6K5k;__Secure-3PSIDCC=APD_SKGZiD_oADybPbiLdc6--9xSD6lvVUJWLihc1FgaCQ-nOf9ucAACJ1ZJL_0W0e5tbIsufA;_ga=GA1.1.139148038.1787994078;_ga_7ZL2Y67NVH=GS2.1.s1796314598$o17$g1$t1796316879$j59$l0$h0;_ga_P1DBVKWT6V=GS2.1.s1796314598$o31$g1$t1796316879$j59$l0$h1245747753;HSID=AOWSiZTVblPND1EWw;SID=g.a000FQl9X4RUDqTl3rz4DSa3Xdhxvb-HPetLXfkyxtLYF_x7LKbegGlq5z2-uojqS2IDROxnWQACgYKAUwSARISFQHGX2Mi9b4OtSBMnQfPHRWWeStLpRoVAUF8yKq1wTn_oB_qcejDKivSzgKM0076;SIDCC=APD_SKHdhHOGXpobFZD-9xDdyDzAM4uU5Xm1KnWNpmPF4Df85Xm38R65Irb5rqRbb_hXPd1Wgik;SSID=AWKUzJDOHz2zMQvVJ'" >> /app/defaults/config.yaml && \
    echo "  - id: 'account2'" >> /app/defaults/config.yaml && \
    echo "    cookies: 'SAPISID=7IaXdKJ9wvAHE3j4/AkhUPWdCKS8xeCGR7;__Secure-3PAPISID=7IaXdKJ9wvAHE3j4/AkhUPWdCKS8xeCGR7;_ga_RJSPDF5Y0Q=GS2.1.s1796317123$o3$g1$t1796317933$j58$l0$h0;_gcl_au=1.1.673122477.1795617726.1147602404.1796317123.1796317850.1238242433.1796317123.1796317873;NID=CrgCCAES6gEBM9Agl-nXvYG81m__0YFOif_OcRJJas50NeB8-NZjlKxFJPr54i5SU89bDHA-OO1P-5-3dRsnevPggAIEwbRFwmMWtvxYus5ap1bQVMOGR3bX1yBc51Z5NzRtMTUWQokAKJHnpIpw4doNaZEKL3ygAOMJymg673DBugDUTGLQrJRadWrX0VFljxjNt-jCWQ51KcI0iQtj0S1YyhYRIzbgBDEHSYn0gMBFiXQyS_fBoG5pyJHlTrFSqM6zahNHoa8QXpsEiG1FyznK-AHCKamH23B3qnrdQZfsz6EIxeWezlJMXUzF3ntGWV8oATJFAXBKQs9cyauOq-rzz8Pus4JVEBo88YRl2ouoFEYsaAf_DZaMl5rD-PKYFEFMPzylijPo9eBLewAawip1cyQ3C3-qnssN;APISID=BAJyVwH-2Iu4eGez/AD7XNHuVZvTlZgjb4;__Secure-1PAPISID=7IaXdKJ9wvAHE3j4/AkhUPWdCKS8xeCGR7;__Secure-3PSID=g.a000FAl5-Umn3739saR50ibUmsiWhXjxOnA2UMLjA9ZAewJJ-xUvdaApqBFEimcfBUuv1GOltgACgYKAQcSARYSFQHGX2MiCxUPehQTKMg1w2KKnFkgyRoVAUF8yKqHkdspZsU-V_1K-itIeczs0076;__Secure-1PSID=g.a000FAl5-Umn3739saR50ibUmsiWhXjxOnA2UMLjA9ZAewJJ-xUv6fOn7grmo1FgWpVfS0zKYQACgYKAX8SARYSFQHGX2MiDpe_QFbtsL6_r6tH3H6AXxoVAUF8yKrlxEw5IDczDtADlmQrDuQM0076;__Secure-1PSIDCC=APD_SKFjaL7EhFpBRZ83efa4Eg_7mKwnS6kbYiPoeQMG-XCf9p99nB67O8RbiGneY-evP8wZoA;__Secure-3PSIDCC=APD_SKFAZ7DVOzlEe-L8HE08PdGR78t1qlJ6sPmTzeOL2dQwVNVgvaZziZ6EOPB-xGinmLzX6g;_ga=GA1.1.839967867.1795617726;_ga_7ZL2Y67NVH=GS2.1.s1796317125$o3$g1$t1796317933$j58$l0$h0;_ga_P1DBVKWT6V=GS2.1.s1796317125$o3$g1$t1796317933$j58$l0$h1283541235;HSID=AHFFBz2Mu3fl6xG1b;SID=g.a000FAl5-Umn3739saR50ibUmsiWhXjxOnA2UMLjA9ZAewJJ-xUvjhVJ9pEVRcoIs2PtToJzxAACgYKAecSARYSFQHGX2MiTh1p5pQhDPgF3QiO8dDxNhoVAUF8yKqNWihMbuCd4UPMM--1xv5r0076;SIDCC=APD_SKE56HqD2Jjb9de7cocwd6kBkiZwnBNnpxZBUen1OQb_S8WXLzY21TSv-gCsMX4wGqtLXw;SSID=A6JigOSI41gT5RBQF'" >> /app/defaults/config.yaml
# =========================================================

# Create necessary directories
RUN mkdir -p /app/data /tmp

# Set permissions
RUN chmod +x /app/main.py /app/docker-entrypoint.sh

# Expose API server port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:8080/health || exit 1

# Container entrypoint and default command
ENTRYPOINT ["/app/docker-entrypoint.sh"]
CMD ["python3", "main.py", "server", "--port", "8080"]

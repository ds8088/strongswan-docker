FROM alpine:3.25 AS builder

RUN apk add --no-cache build-base linux-headers libcap-dev openssl-dev tar bzip2

WORKDIR /src
ADD --checksum=sha256:d67e527b9d5c4293e5f018e58736e2617f51a2c1761665ca1b6ff34cf3a0421c \
    https://download.strongswan.org/strongswan-6.2.0.tar.bz2 /tmp/strongswan.tar.bz2

RUN tar -xjf /tmp/strongswan.tar.bz2 --strip-components=1 && \
    ./configure \
        --prefix=/usr \
        --sysconfdir=/etc \
        --libexecdir=/usr/lib \
        --with-ipsecdir=/usr/lib/strongswan \
        --with-capabilities=libcap \
        --with-user=ipsec \
        --with-group=ipsec \
        --enable-openssl \
        --enable-eap-identity \
        --enable-eap-mschapv2 \
        --enable-eap-radius \
        $(if [ "$(apk --print-arch)" = x86_64 ]; then echo --enable-aesni; fi) && \
    make -j"$(nproc)" && \
    make DESTDIR=/out install-strip

FROM alpine:3.25

RUN apk add --no-cache libcap2 libcrypto3 iproute2-minimal nftables inotify-tools && \
    addgroup -S ipsec && \
    adduser -S -D -H -G ipsec ipsec

COPY --from=builder /out/ /

RUN mkdir -p \
    /etc/swanctl/conf.d \
    /etc/swanctl/private \
    /etc/swanctl/x509ca \
    /etc/swanctl/x509

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# /config/strongswan.conf: strongSwan config
# /config/swanctl.conf: swanctl config
# /config/rules.nft: nftables rule file
# /config/certs/cert.crt: strongSwan certificate (or full certificate chain)
# /config/certs/key.key: strongSwan private key
# /config/certs/ca.crt: single CA certificate (optional)
# /config/certs/ca/: directory of CA certificates (optional)

VOLUME ["/config"]

EXPOSE 500/udp 4500/udp

ENTRYPOINT ["/entrypoint.sh"]

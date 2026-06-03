FROM alpine:3.20

RUN addgroup -S lab \
    && adduser -S -G lab lab \
    && mkdir -p /lab /var/log/lab \
    && chown -R lab:lab /lab /var/log/lab

WORKDIR /lab
COPY generate-logs.sh /lab/generate-logs.sh
RUN chmod +x /lab/generate-logs.sh

USER lab
ENV LAB_LOG_DIR=/var/log/lab
ENV LOG_INTERVAL_SECONDS=2

CMD ["/lab/generate-logs.sh"]

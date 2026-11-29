CHANNEL_ID_FILE := .webhook-channel-id
CHANNEL_ID = $(shell [ -s $(CHANNEL_ID_FILE) ] || (uuidgen 2>/dev/null || cat /proc/sys/kernel/random/uuid) | tr A-Z a-z > $(CHANNEL_ID_FILE); cat $(CHANNEL_ID_FILE))

install-webhook-over-websocket:
	go install github.com/nonchan7720/webhook-over-websocket@v1.9.0

run-webhook-server: install-webhook-over-websocket
	~/go/bin/webhook-over-websocket client \
	  --server-url https://local-webhook-apex-common.test.mfw.work \
	  --target-url http://localhost:3000 \
	  --channel-id $(CHANNEL_ID) \
	  --follow-redirects=false \
	  --disabled-transfer-request-timeout

run/server:
	RAILS_RELATIVE_URL_ROOT=/webhook/$(CHANNEL_ID) rails s

preview-url:
	@echo https://local-webhook-apex-common.test.mfw.work/webhook/$(CHANNEL_ID)/


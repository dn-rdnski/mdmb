VERSION = $(shell git describe --tags --always --dirty)
LDFLAGS=-ldflags "-X main.version=$(VERSION)"
OSARCH=$(shell go env GOHOSTOS)-$(shell go env GOHOSTARCH)
PKCS7_VENDOR = vendor/github.com/smallstep/pkcs7
SCEP_3DES_PATCH = patches/scep-3des.patch

MDMB=\
	mdmb-darwin-amd64 \
	mdmb-darwin-arm64 \
	mdmb-linux-amd64 \
	mdmb-windows-amd64.exe

my: mdmb-$(OSARCH)

$(MDMB): cmd/mdmb | patch-scep-3des
	GOOS=$(word 2,$(subst -, ,$@)) GOARCH=$(word 3,$(subst -, ,$(subst .exe,,$@))) go build -mod vendor $(LDFLAGS) -o $@ ./$<

patch-scep-3des:
	@set -eu; \
	apply_patch() { git apply --directory="$(PKCS7_VENDOR)" "$$@" "$(SCEP_3DES_PATCH)"; }; \
	if apply_patch --check --reverse 2>/dev/null; then \
		printf '%s\n' 'SCEP 3DES patch is already applied.'; \
	elif apply_patch --check 2>/dev/null; then \
		apply_patch; \
		printf '%s\n' 'Applied SCEP 3DES patch.'; \
	elif [ ! -e "$(PKCS7_VENDOR)/encrypt_3des_test.go" ] && \
		apply_patch --check --reverse --include="$(PKCS7_VENDOR)/encrypt.go" 2>/dev/null; then \
		apply_patch --include="$(PKCS7_VENDOR)/encrypt_3des_test.go"; \
		printf '%s\n' 'Completed SCEP 3DES patch by adding the missing test.'; \
	else \
		printf '%s\n' 'SCEP 3DES patch does not match the vendored PKCS#7 files.' >&2; \
		apply_patch --check; \
		exit 1; \
	fi

%-$(VERSION).zip: %.exe
	rm -f $@
	zip $@ $<

%-$(VERSION).zip: %
	rm -f $@
	zip $@ $<

clean:
	rm -f mdmb-*

release: $(foreach bin,$(MDMB),$(subst .exe,,$(bin))-$(VERSION).zip)

.PHONY: my $(MDMB) patch-scep-3des clean release

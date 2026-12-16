#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPENWRT_DIR="${1:-$(pwd)}"
MT_WIFI_DIR="${OPENWRT_DIR}/package/mtk/drivers/mt_wifi"
DRIVER_SRC="${MT_WIFI_DIR}/src"
PATCH_SOURCE="${ROOT_DIR}/patches/mt_wifi/025-fix-saenguine.patch"
PATCH_NAME="${PATCH_SOURCE##*/}"
EXPECTED_PKG_VERSION='PKG_VERSION:=7.6.6.1-$(PKG_SUFFIX)'

if [ ! -f "${MT_WIFI_DIR}/Makefile" ] || [ ! -d "${DRIVER_SRC}/mt_wifi" ]; then
	echo "mt_wifi package source not found under ${MT_WIFI_DIR}" >&2
	exit 1
fi

if ! grep -Fq "${EXPECTED_PKG_VERSION}" "${MT_WIFI_DIR}/Makefile"; then
	echo "Unsupported mt_wifi package version; expected ${EXPECTED_PKG_VERSION}" >&2
	exit 1
fi

# include/kernel.mk selects patches-6.6 when present, otherwise patches.
PATCH_QUEUE="${MT_WIFI_DIR}/patches"
if [ -d "${MT_WIFI_DIR}/patches-6.6" ]; then
	PATCH_QUEUE="${MT_WIFI_DIR}/patches-6.6"
fi
mkdir -p "${PATCH_QUEUE}"
PATCH_TARGET="${PATCH_QUEUE}/${PATCH_NAME}"

if [ -e "${PATCH_TARGET}" ] && ! cmp -s "${PATCH_SOURCE}" "${PATCH_TARGET}"; then
	echo "A different patch already uses ${PATCH_TARGET}" >&2
	exit 1
fi

if patch --dry-run --batch --forward -p1 -d "${DRIVER_SRC}" -i "${PATCH_SOURCE}" >/dev/null 2>&1; then
	if [ ! -e "${PATCH_TARGET}" ]; then
		cp "${PATCH_SOURCE}" "${PATCH_TARGET}"
	fi
	echo "Staged ${PATCH_NAME} for mt_wifi 7.6.6.1 in ${PATCH_QUEUE}"
elif patch --dry-run --batch --reverse -p1 -d "${DRIVER_SRC}" -i "${PATCH_SOURCE}" >/dev/null 2>&1; then
	echo "mt_wifi source already contains this patch; not staging a duplicate"
else
	echo "SAEnguine patch does not apply cleanly to this mt_wifi source; refusing an unverified build" >&2
	exit 1
fi

sha256sum "${PATCH_SOURCE}"


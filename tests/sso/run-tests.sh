#!/usr/bin/env bash
# Run the SSO module tests (provider plugins, proxy, local launcher).
set -euo pipefail
cd "$(dirname "$0")/../.."
node --test tests/sso/*.test.mjs

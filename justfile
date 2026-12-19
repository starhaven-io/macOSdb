# Build

# Build the Swift package
build:
    swift build

# Clean build artifacts
clean:
    swift package clean

# Test

# Run Swift tests
test:
    swift test

# Run tests with code coverage
test-cov:
    swift test --enable-code-coverage

# Lint

# fleet:block audit
audit:
    zizmor --strict-collection --persona auditor .github/workflows/
# fleet:end

# Run SwiftLint
lint:
    swiftlint --strict --no-cache

# Validate JSON data files
lint-json:
    ruby scripts/lint-json.rb

# Test repository scripts
test-scripts:
    bundle exec ruby scripts/test.rb

# Check for typos
typos:
    typos

# Site

# Build the site
site-build:
    cd site && npm run build

# Start the site dev server
site-dev:
    cd site && npm run dev

# Run site unit tests
site-test:
    cd site && npm test

# Format site files with Prettier
site-format:
    cd site && npm run format

# Check site formatting
site-format-check:
    cd site && npm run format:check

# Install site dependencies
site-install:
    cd site && npm ci --strict-allow-scripts

# fleet:block npm-policy
# Verify every dependency install script is denied or exactly approved
npm-policy:
    node scripts/check-npm-install-policy.mjs site
# fleet:end

# Preview the built site
site-preview:
    cd site && npm run preview

# Check for broken links in the built site and README
lychee: site-build
    cd site && lychee --config ../lychee.toml --root-dir "$(pwd)/.cloudflare/output/v1/workers/default/assets" --remap "^https://macosdb[.]com/404/$ file://$(pwd)/.cloudflare/output/v1/workers/default/assets/404.html" --remap "^https://macosdb[.]com/ file://$(pwd)/.cloudflare/output/v1/workers/default/assets/" '.cloudflare/output/v1/workers/default/assets/**/*.html' ../README.md ../SECURITY.md ../CONTRIBUTING.md '../docs/**/*.md'

# Check

# Run all checks
check:
    #!/usr/bin/env bash
    set -euo pipefail
    failed=0
    skipped=()
    run() {
        echo "--- $1 ---"
        if ! "$@"; then
            failed=1
        fi
    }
    skip() {
        echo "--- $1 --- skipped ($2 not found)"
        skipped+=("$2 (brew install $3)")
    }
    run node scripts/check-npm-install-policy.mjs site
    run npm --prefix site ci --strict-allow-scripts
    if command -v swiftlint &>/dev/null; then
        run swiftlint --strict --no-cache
    else
        skip lint swiftlint swiftlint
    fi
    run ruby scripts/lint-json.rb
    run bundle exec ruby scripts/test.rb
    if command -v typos &>/dev/null; then
        run typos
    else
        skip typos typos typos-cli
    fi
    if command -v zizmor &>/dev/null; then
        run zizmor --strict-collection --persona auditor .github/workflows/
    else
        skip audit zizmor zizmor
    fi
    run swift test
    echo "--- site-format-check ---"
    (cd site && npm run format:check) || failed=1
    echo "--- site-type-check ---"
    (cd site && npm run check) || failed=1
    echo "--- site-test ---"
    (cd site && npm test) || failed=1
    echo "--- site-build ---"
    (cd site && npm run build) || failed=1
    echo "--- site-routes ---"
    (cd site && npm run check:routes) || failed=1
    echo "--- site-deploy-dry ---"
    (cd site && CF_SEND_TELEMETRY=false npm run deploy:dry) || failed=1
    if command -v lychee &>/dev/null; then
        run lychee --config lychee.toml --root-dir "$(pwd)/site/.cloudflare/output/v1/workers/default/assets" --remap "^https://macosdb[.]com/404/$ file://$(pwd)/site/.cloudflare/output/v1/workers/default/assets/404.html" --remap "^https://macosdb[.]com/ file://$(pwd)/site/.cloudflare/output/v1/workers/default/assets/" 'site/.cloudflare/output/v1/workers/default/assets/**/*.html' README.md SECURITY.md CONTRIBUTING.md 'docs/**/*.md'
    else
        skip links lychee lychee
    fi
    if [ ${#skipped[@]} -gt 0 ]; then
        echo ""
        echo "Checks skipped due to missing tools:"
        for tool in "${skipped[@]}"; do
            echo "  - $tool"
        done
        failed=1
    fi
    exit $failed

# fleet:block install-hooks
# Install git hooks (AI trailer guard + DCO sign-off + pre-push checks). Run once per clone.
install-hooks:
    git config core.hooksPath .githooks
# fleet:end

# fleet:block pinprick-audit
pinprick-audit:
    pinprick audit .
# fleet:end

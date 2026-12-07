#!/bin/bash
# Standalone check: is Git / Java / Maven installed and correct?
# Usage:
#   ./scripts/check-tools.sh           # requires Java >= 17 (project java.version)
#   ./scripts/check-tools.sh 21        # require Java >= 21 instead
#   ./scripts/check-tools.sh ""        # accept any Java version
# Exit code 0 = everything OK, 1 = something is wrong.

MIN_JAVA="${1-17}"
FAILURES=0

echo "=== Checking system tools ==="
echo "Minimum Java major version: ${MIN_JAVA:-any}"
echo

# ---------- Git ----------
echo "--- Git ---"
if command -v git >/dev/null 2>&1; then
    echo "[OK]   git found at $(command -v git)"
    git --version
else
    echo "[FAIL] git not found in PATH"
    FAILURES=$((FAILURES + 1))
fi
echo

# ---------- Java ----------
echo "--- Java ---"
if command -v java >/dev/null 2>&1; then
    echo "[OK]   java found at $(command -v java)"
    JAVA_RAW=$(java -version 2>&1 | head -n 1)
    echo "       $JAVA_RAW"

    JAVA_MAJOR=$(echo "$JAVA_RAW" | sed -E 's/.*version "([0-9]+).*/\1/')
    if [ "$JAVA_MAJOR" = "1" ]; then
        JAVA_MAJOR=$(echo "$JAVA_RAW" | sed -E 's/.*version "1\.([0-9]+).*/\1/')
    fi

    case "$JAVA_MAJOR" in
        ''|*[!0-9]*)
            echo "[FAIL] Could not parse Java major version from: $JAVA_RAW"
            FAILURES=$((FAILURES + 1))
            JAVA_MAJOR=0
            ;;
    esac

    if [ -n "$MIN_JAVA" ] && [ "$JAVA_MAJOR" -lt "$MIN_JAVA" ]; then
        echo "[FAIL] Expected Java >= $MIN_JAVA but found Java $JAVA_MAJOR"
        FAILURES=$((FAILURES + 1))
    else
        echo "[OK]   Java major version: $JAVA_MAJOR"
    fi

    if [ -z "$JAVA_HOME" ]; then
        echo "[WARN] JAVA_HOME is not set (some Jenkins/Maven plugins need it)"
        echo "       Fix: export JAVA_HOME=$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
    else
        echo "[OK]   JAVA_HOME=$JAVA_HOME"
    fi
else
    echo "[FAIL] java not found in PATH"
    FAILURES=$((FAILURES + 1))
fi
echo

# ---------- Maven ----------
echo "--- Maven ---"
if command -v mvn >/dev/null 2>&1; then
    echo "[OK]   mvn found at $(command -v mvn)"
    if mvn -version >/dev/null 2>&1; then
        mvn -version 2>&1 | head -n 3
        echo "[OK]   Maven is working"
    else
        echo "[FAIL] mvn exists but 'mvn -version' failed"
        FAILURES=$((FAILURES + 1))
    fi
else
    echo "[FAIL] mvn not found in PATH"
    FAILURES=$((FAILURES + 1))
fi
echo

# ---------- Summary ----------
if [ "$FAILURES" -eq 0 ]; then
    echo "SUCCESS: Git, Java and Maven are all installed and correct."
    exit 0
else
    echo "FAILURE: $FAILURES check(s) failed."
    exit 1
fi

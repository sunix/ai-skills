#!/usr/bin/env bash
# NN-section/validate.sh: the section's acceptance criteria, as a script.
#
# Copy it into each section directory and write one check per criterion of the material being
# followed, with the EXACT names later sections will use. A check retyped by hand can carry the
# same typo as the command it checks, and then it passes; a script cannot.
#
# Each check says what it expected, what it saw, and what to type to fix it.
# Exit 0 when every check passes, 1 otherwise. Run it inside the recorded session, before and
# after a fix: the red run and the green run on the same state are the section's proof.
set -u

OK=0; KO=0
pass() { echo "✅ $1"; OK=$((OK+1)); }
fail() { echo "❌ $1"; [[ -n "${2:-}" ]] && echo "   → $2"; KO=$((KO+1)); }

echo "=== 1. <first criterion, as the material states it> ==="
# Example: a namespace that must exist and be Active.
PHASE="$(kubectl get ns observability -o jsonpath='{.status.phase}' 2>/dev/null || true)"
if [[ "$PHASE" == "Active" ]]; then
    pass "namespace observability: Active"
else
    fail "namespace observability: ${PHASE:-absent}" "kubectl create namespace observability"
fi

echo
echo "=== 2. <second criterion> ==="
# Example: a name that later sections depend on. When it is missing, look for what a typo
# looks like (the right URL under another name) and say so, instead of a bare "missing".
URL="https://prometheus-community.github.io/helm-charts"
REPOS="$(helm repo list 2>/dev/null | tail -n +2 || true)"
if echo "$REPOS" | awk '{print $1}' | grep -qx "prometheus-community"; then
    pass "helm repo prometheus-community"
else
    ALIAS="$(echo "$REPOS" | awk -v u="$URL" '$2==u{print $1}')"
    if [[ -n "$ALIAS" ]]; then
        fail "helm repo prometheus-community missing, but its URL is declared as \"$ALIAS\"" \
             "helm repo remove $ALIAS && helm repo add prometheus-community $URL"
    else
        fail "helm repo prometheus-community missing" "helm repo add prometheus-community $URL"
    fi
fi

echo
if [[ $KO -eq 0 ]]; then
    echo "✅ Section validated ($OK checks)."
else
    echo "❌ $KO check(s) failed, $OK passed."
    exit 1
fi

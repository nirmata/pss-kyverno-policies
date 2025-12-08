#!/bin/bash

# Test all policies systematically
set -e

POLICIES=(
    "check-fsgroup-supplementalgroup"
    "disallow-capabilities"
    "disallow-capabilities-strict"
    "disallow-host-namespaces"
    "disallow-host-path"
    "disallow-host-ports"
    "disallow-host-ports-range"
    "disallow-host-process"
    "disallow-privilege-escalation"
    "disallow-privileged-containers"
    "disallow-proc-mount"
    "disallow-selinux"
    "ensure-readonly-hostpath"
    "limit-hostpath-vols"
    "require-ro-rootfs"
    "require-run-as-non-root-user"
    "require-run-as-nonroot"
    "restrict-apparmor-profiles"
    "restrict-seccomp"
    "restrict-seccomp-strict"
    "restrict-sysctls"
    "restrict-volume-types"
)

PASSED=0
FAILED=0
ISSUES=()

for policy in "${POLICIES[@]}"; do
    echo "=========================================="
    echo "Testing: $policy"
    echo "=========================================="
    
    POLICY_DIR="$policy"
    POLICY_FILE="$POLICY_DIR/policy.yaml"
    GOOD_RESOURCE="$POLICY_DIR/good-resource.yaml"
    BAD_RESOURCE="$POLICY_DIR/bad-resource.yaml"
    
    # Create enforce version
    TEMP_POLICY="/tmp/${policy}-enforce.yaml"
    sed 's/validationFailureAction: Audit/validationFailureAction: Enforce/g' "$POLICY_FILE" | \
        sed 's/validationFailureAction: audit/validationFailureAction: Enforce/g' > "$TEMP_POLICY"
    
    # Apply policy
    echo "  Applying policy..."
    if ! kubectl apply -f "$TEMP_POLICY" > /dev/null 2>&1; then
        echo "  ✗ FAILED: Could not apply policy"
        FAILED=$((FAILED + 1))
        ISSUES+=("$policy: Could not apply policy")
        rm -f "$TEMP_POLICY"
        continue
    fi
    
    sleep 1
    
    # Test good resource
    echo "  Testing good resource..."
    GOOD_RESULT=""
    if kubectl apply -f "$GOOD_RESOURCE" > /dev/null 2>&1; then
        echo "  ✓ Good resource passed (expected)"
        GOOD_RESULT="PASS"
        kubectl delete -f "$GOOD_RESOURCE" --ignore-not-found=true > /dev/null 2>&1
    else
        echo "  ✗ Good resource failed (unexpected!)"
        GOOD_RESULT="FAIL"
    fi
    
    # Test bad resource
    echo "  Testing bad resource..."
    BAD_RESULT=""
    if kubectl apply -f "$BAD_RESOURCE" > /dev/null 2>&1; then
        echo "  ✗ Bad resource passed (unexpected - policy not working!)"
        BAD_RESULT="FAIL"
        kubectl delete -f "$BAD_RESOURCE" --ignore-not-found=true > /dev/null 2>&1
    else
        echo "  ✓ Bad resource blocked (expected)"
        BAD_RESULT="PASS"
    fi
    
    # Cleanup policy
    kubectl delete -f "$TEMP_POLICY" --ignore-not-found=true > /dev/null 2>&1
    rm -f "$TEMP_POLICY"
    
    # Evaluate results
    if [ "$GOOD_RESULT" == "PASS" ] && [ "$BAD_RESULT" == "PASS" ]; then
        echo "  ✓✓ Policy working correctly"
        PASSED=$((PASSED + 1))
    else
        echo "  ✗✗ Policy has issues"
        FAILED=$((FAILED + 1))
        if [ "$GOOD_RESULT" == "FAIL" ]; then
            ISSUES+=("$policy: Good resource failed")
        fi
        if [ "$BAD_RESULT" == "FAIL" ]; then
            ISSUES+=("$policy: Bad resource was not blocked")
        fi
    fi
    
    echo ""
done

echo "=========================================="
echo "SUMMARY"
echo "=========================================="
echo "Passed: $PASSED"
echo "Failed: $FAILED"
echo ""
if [ ${#ISSUES[@]} -gt 0 ]; then
    echo "Issues found:"
    for issue in "${ISSUES[@]}"; do
        echo "  - $issue"
    done
fi


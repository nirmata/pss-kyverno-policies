#!/bin/bash

# Script to test all Kyverno policies
# For each policy: apply in enforce mode, test good resource (should pass), test bad resource (should fail)

POLICIES_DIR="."
RESULTS_FILE="test-results.txt"

echo "=== Kyverno Policy Test Results ===" > "$RESULTS_FILE"
echo "Started at: $(date)" >> "$RESULTS_FILE"
echo "" >> "$RESULTS_FILE"

test_policy() {
    local policy_dir=$1
    local policy_name=$(basename "$policy_dir")
    
    echo "Testing policy: $policy_name"
    echo "=== Testing $policy_name ===" >> "$RESULTS_FILE"
    
    # Read policy and change validationFailureAction to Enforce
    local policy_file="$policy_dir/policy.yaml"
    if [ ! -f "$policy_file" ]; then
        echo "ERROR: Policy file not found: $policy_file" >> "$RESULTS_FILE"
        return 1
    fi
    
    # Create temporary policy file with enforce mode
    local temp_policy="/tmp/${policy_name}-enforce.yaml"
    sed 's/validationFailureAction: Audit/validationFailureAction: Enforce/g' "$policy_file" | \
        sed 's/validationFailureAction: audit/validationFailureAction: Enforce/g' > "$temp_policy"
    
    # Apply policy
    echo "  Applying policy..." >> "$RESULTS_FILE"
    if kubectl apply -f "$temp_policy" 2>&1 | tee -a "$RESULTS_FILE"; then
        echo "  ✓ Policy applied successfully" >> "$RESULTS_FILE"
    else
        echo "  ✗ Failed to apply policy" >> "$RESULTS_FILE"
        rm -f "$temp_policy"
        return 1
    fi
    
    # Wait a moment for policy to be ready
    sleep 2
    
    # Test good resource (should succeed)
    local good_resource="$policy_dir/good-resource.yaml"
    if [ -f "$good_resource" ]; then
        echo "  Testing good resource..." >> "$RESULTS_FILE"
        if kubectl apply -f "$good_resource" 2>&1 | tee -a "$RESULTS_FILE"; then
            echo "  ✓ Good resource applied successfully (expected)" >> "$RESULTS_FILE"
            # Clean up good resource
            kubectl delete -f "$good_resource" --ignore-not-found=true 2>&1 >> "$RESULTS_FILE"
        else
            echo "  ✗ Good resource failed to apply (unexpected!)" >> "$RESULTS_FILE"
        fi
    fi
    
    # Test bad resource (should fail)
    local bad_resource="$policy_dir/bad-resource.yaml"
    if [ -f "$bad_resource" ]; then
        echo "  Testing bad resource..." >> "$RESULTS_FILE"
        if kubectl apply -f "$bad_resource" 2>&1 | tee -a "$RESULTS_FILE"; then
            echo "  ✗ Bad resource applied successfully (unexpected - policy may not be working!)" >> "$RESULTS_FILE"
            # Clean up bad resource
            kubectl delete -f "$bad_resource" --ignore-not-found=true 2>&1 >> "$RESULTS_FILE"
        else
            echo "  ✓ Bad resource correctly blocked (expected)" >> "$RESULTS_FILE"
        fi
    fi
    
    # Delete policy
    echo "  Cleaning up policy..." >> "$RESULTS_FILE"
    kubectl delete -f "$temp_policy" --ignore-not-found=true 2>&1 >> "$RESULTS_FILE"
    rm -f "$temp_policy"
    
    echo "" >> "$RESULTS_FILE"
    return 0
}

# Test all policies
for dir in */; do
    if [ -d "$dir" ] && [ -f "$dir/policy.yaml" ]; then
        test_policy "$dir"
    fi
done

echo "Completed at: $(date)" >> "$RESULTS_FILE"
echo ""
echo "Test results saved to: $RESULTS_FILE"
cat "$RESULTS_FILE"


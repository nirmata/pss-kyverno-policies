# Limit hostPath Volumes to Specific Directories

## Quick Test Guide

This policy validates pod controllers (Deployments, StatefulSets, DaemonSets, Jobs, CronJobs, ReplicaSets) to ensure they comply with pod security standards.

### Testing the Policy

1. **Apply the policy** (in Audit mode for testing):
   ```bash
   kubectl apply -f policy.yaml
   ```

2. **Test with good resource** (should succeed):
   ```bash
   kubectl apply -f good-resource.yaml
   ```
   The good resource should be created successfully as it complies with the policy.

3. **Test with bad resource** (should fail in Enforce mode, or generate PolicyReport in Audit mode):
   ```bash
   kubectl apply -f bad-resource.yaml
   ```
   - In **Enforce mode**: The bad resource will be blocked and you'll see an admission error.
   - In **Audit mode**: The bad resource will be created, but a PolicyReport will be generated showing the violation.

4. **Check PolicyReports** (if in Audit mode):
   ```bash
   kubectl get policyreports -A
   kubectl describe policyreport <report-name>
   ```

5. **Cleanup**:
   ```bash
   kubectl delete -f good-resource.yaml --ignore-not-found=true
   kubectl delete -f bad-resource.yaml --ignore-not-found=true
   kubectl delete -f policy.yaml --ignore-not-found=true
   ```

### Policy Modes

- **Audit mode** (default): Resources are allowed but violations are recorded in PolicyReports
- **Enforce mode**: Non-compliant resources are blocked at admission time

To switch to Enforce mode, edit `policy.yaml` and change:
```yaml
validationFailureAction: Audit
```
to:
```yaml
validationFailureAction: Enforce
```

# Testing Gitleaks Pipeline

This document explains how to test that the gitleaks pipeline correctly detects secrets and fails the build.

## Test File

The file `test-secrets.txt` contains **FAKE** secrets that are designed to trigger gitleaks detection. These are:
- **NOT real secrets**
- **Safe to commit** (they're fake/test values)
- **Will cause the pipeline to fail** (which is the desired behavior for testing)

## How to Test

### Option 1: Test Locally First

1. Make sure gitleaks is installed:
   ```bash
   ./check-gitleaks.sh --install
   ```

2. Run the scan locally:
   ```bash
   ./check-gitleaks.sh
   ```

3. You should see gitleaks detect the secrets in `test-secrets.txt` and exit with code 1.

### Option 2: Test in GitHub Actions Pipeline

1. **Commit the test file** to your repository:
   ```bash
   git add test-secrets.txt
   git commit -m "test: Add test secrets file to verify gitleaks pipeline"
   git push
   ```

2. **Watch the pipeline fail**: The GitHub Actions workflow will:
   - Detect the secrets in `test-secrets.txt`
   - Generate a report
   - Upload artifacts
   - **Fail the pipeline** (exit code 1)

3. **Verify the failure**: Check the Actions tab in GitHub to see:
   - The scan detected secrets
   - The pipeline failed as expected
   - Artifacts were uploaded with the report

### Option 3: Test with Pull Request

1. Create a new branch:
   ```bash
   git checkout -b test-gitleaks-detection
   ```

2. Add the test file and commit:
   ```bash
   git add test-secrets.txt
   git commit -m "test: Verify gitleaks detects secrets"
   git push origin test-gitleaks-detection
   ```

3. Create a Pull Request

4. The pipeline will:
   - Run the gitleaks scan
   - Detect the secrets
   - **Comment on the PR** with the findings
   - **Fail the pipeline**

## Cleaning Up After Testing

Once you've verified the pipeline works correctly:

1. **Remove the test file**:
   ```bash
   git rm test-secrets.txt
   git commit -m "chore: Remove test secrets file"
   git push
   ```

2. Or **add it to .gitleaksignore** if you want to keep it for future testing:
   ```bash
   echo "test-secrets.txt" >> .gitleaksignore
   git add .gitleaksignore
   git commit -m "chore: Ignore test secrets file"
   git push
   ```

## Expected Behavior

✅ **Pipeline should FAIL** when secrets are detected
✅ **Report should be generated** and uploaded as artifact
✅ **PR comments should be posted** (if testing via PR)
✅ **Exit code should be 1** (indicating secrets found)

## What Secrets Are in the Test File?

The `test-secrets.txt` file contains fake examples of:
- AWS Access Keys
- GitHub Tokens
- API Keys
- Database Passwords
- Private Keys (RSA, SSH)
- Google API Keys
- Slack Tokens
- Stripe Keys
- JWT Secrets
- Connection Strings
- Email Passwords

All values are **fake** and **safe** - they're just patterns that gitleaks recognizes as potential secrets.

## Troubleshooting

If the pipeline doesn't fail:

1. Check that `test-secrets.txt` is committed and pushed
2. Verify the workflow file is in `.github/workflows/gitleaks.yml`
3. Check the Actions logs to see if gitleaks ran
4. Ensure the script has execute permissions (the workflow handles this)

If you want to test without committing:

1. Use the `--no-git` flag to scan files directly:
   ```bash
   ./check-gitleaks.sh --no-git
   ```


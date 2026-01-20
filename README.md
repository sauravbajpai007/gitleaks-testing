# Gitleaks Security Scanner 

This repository contains scripts and workflows to scan your GitHub project for secrets and sensitive information using [gitleaks](https://github.com/gitleaks/gitleaks).

## What is Gitleaks?

Gitleaks is a SAST tool that detects hardcoded secrets like passwords, API keys, and tokens in git repositories. It helps prevent accidental exposure of sensitive information.

## Files

- `check-gitleaks.sh` - Bash script for local scanning
- `.github/workflows/gitleaks.yml` - GitHub Actions workflow for automated scanning
- `test-secrets.txt` - Test file with fake secrets to verify pipeline detection (see [TESTING.md](TESTING.md))
- `TESTING.md` - Guide for testing the gitleaks pipeline

## Installation

### Install Gitleaks

Choose one of the following methods:

**Using Homebrew (macOS/Linux):**
```bash
brew install gitleaks
```

**Using Go:**
```bash
go install github.com/gitleaks/gitleaks/v8@latest
```

**Using Docker:**
```bash
docker pull zricethezav/gitleaks:latest
```

**Download Binary:**
Visit [gitleaks releases](https://github.com/gitleaks/gitleaks/releases) and download the appropriate binary for your platform.

## Usage

### CI/CD Integration

The script automatically detects CI/CD environments (GitHub Actions, GitLab CI, Jenkins, Travis, CircleCI) and:
- Enables auto-installation of gitleaks
- Enables verbose output
- Generates JSON reports automatically
- Provides proper exit codes for pipeline failures

### Local Script

Run the bash script to scan your repository:

```bash
# Scan current directory
./check-gitleaks.sh

# Auto-install gitleaks if missing, then scan
./check-gitleaks.sh --install

# Scan specific repository path
./check-gitleaks.sh -p /path/to/repository

# Verbose output with JSON report
./check-gitleaks.sh -v --report report.json

# Scan files without git history
./check-gitleaks.sh --no-git

# Show help
./check-gitleaks.sh --help
```

### GitHub Actions

The workflow file (`.github/workflows/gitleaks.yml`) uses the custom script and will automatically:
- Run on pushes and pull requests to main/master/develop branches
- Run weekly on Mondays
- Can be triggered manually via workflow_dispatch
- Auto-install gitleaks if not present
- Generate JSON reports and upload as artifacts
- Comment on pull requests if secrets are detected
- Fail the pipeline if secrets are found

To use it:
1. Copy the `.github/workflows/gitleaks.yml` file to your repository
2. Copy the `check-gitleaks.sh` script to your repository root
3. The workflow will run automatically on the configured events

The workflow uses the script which automatically detects the CI environment and configures itself accordingly.

### Docker

If you prefer using Docker:

```bash
# Scan current directory
docker run -v $(pwd):/path zricethezav/gitleaks:latest detect --source /path --verbose

# Scan with report
docker run -v $(pwd):/path zricethezav/gitleaks:latest detect --source /path --report-path /path/report.json
```

## Options

The script supports the following options:

- `-p, --path PATH` - Path to the repository to scan (default: current directory)
- `-v, --verbose` - Enable verbose output
- `--no-git` - Scan files directly without git history
- `-r, --report PATH` - Save report to file (JSON format)
- `--install` - Attempt to automatically install gitleaks if not found
- `-h, --help` - Show help message

## Exit Codes

- `0` - No secrets detected
- `1` - Secrets detected or script error

## Testing the Pipeline

To verify that the gitleaks pipeline correctly detects secrets and fails the build, see [TESTING.md](TESTING.md).

Quick test:
1. Commit the included `test-secrets.txt` file (contains fake secrets)
2. Push to trigger the pipeline
3. The pipeline should **fail** when it detects the test secrets
4. Remove the test file after verification

## Best Practices

1. **Run scans before committing**: Use the script as a pre-commit hook
2. **CI/CD Integration**: Use the GitHub Actions workflow for automated scanning
3. **Regular scans**: Schedule periodic scans to catch any new secrets
4. **Review findings**: Always review and address detected secrets
5. **Rotate exposed secrets**: If secrets are found, rotate them immediately

## Pre-commit Hook

To use this script as a pre-commit hook, add it to your `.git/hooks/pre-commit`:

```bash
#!/bin/bash
./check-gitleaks.sh --no-git
```

Or use it with the [pre-commit framework](https://pre-commit.com/):

```yaml
repos:
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.18.0
    hooks:
      - id: gitleaks
```

## What Gitleaks Detects

Gitleaks can detect various types of secrets including:
- API keys (AWS, Google, GitHub, etc.)
- Passwords and credentials
- Database connection strings
- Private keys (SSH, RSA, etc.)
- OAuth tokens
- Cloud service credentials
- And many more...

## Configuration

You can create a `.gitleaksignore` file to exclude specific files or patterns from scanning. See the [gitleaks documentation](https://github.com/gitleaks/gitleaks#configuration) for more details.

## License

This project is provided as-is for security scanning purposes.


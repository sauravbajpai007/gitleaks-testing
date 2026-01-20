#!/bin/bash

# Script to check for secrets and sensitive information using gitleaks
# Usage: ./check-gitleaks.sh [options]

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Detect CI/CD environment
CI=false
if [ -n "${CI:-}" ] || [ -n "${GITHUB_ACTIONS:-}" ] || [ -n "${GITLAB_CI:-}" ] || [ -n "${JENKINS_URL:-}" ] || [ -n "${TRAVIS:-}" ] || [ -n "${CIRCLECI:-}" ]; then
    CI=true
fi

# Default options
REPO_PATH="."
VERBOSE=false
NO_GIT=false
REPORT_PATH=""
AUTO_INSTALL=false
EXIT_CODE=0

# In CI, enable auto-install and verbose by default
if [ "$CI" = true ]; then
    AUTO_INSTALL=true
    VERBOSE=true
fi

# Function to print colored messages
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to install gitleaks
install_gitleaks() {
    print_info "Attempting to install gitleaks..."
    echo ""
    
    # In CI/CD, prefer downloading binary for faster installation
    if [ "$CI" = true ]; then
        # Try downloading binary first in CI
        if install_gitleaks_binary; then
            return 0
        fi
    fi
    
    # Try Homebrew first (macOS/Linux)
    if command -v brew &> /dev/null; then
        print_info "Found Homebrew, installing via brew..."
        if brew install gitleaks 2>/dev/null; then
            print_info "✓ gitleaks installed successfully via Homebrew"
            return 0
        fi
    fi
    
    # Try Go install
    if command -v go &> /dev/null; then
        print_info "Found Go, installing via go install..."
        if go install github.com/gitleaks/gitleaks/v8@latest 2>/dev/null; then
            # Add GOPATH/bin to PATH if not already there
            if [ -n "$GOPATH" ] && [[ ":$PATH:" != *":$GOPATH/bin:"* ]]; then
                export PATH="$PATH:$GOPATH/bin"
                if [ "$CI" = false ]; then
                    print_warning "gitleaks installed but $GOPATH/bin may not be in your PATH"
                    print_warning "Add this to your ~/.bashrc or ~/.zshrc: export PATH=\$PATH:\$GOPATH/bin"
                fi
            fi
            print_info "✓ gitleaks installed successfully via Go"
            return 0
        fi
    fi
    
    # Try downloading binary (fallback)
    if install_gitleaks_binary; then
        return 0
    fi
    
    print_error "Failed to install gitleaks automatically"
    return 1
}

# Function to install gitleaks binary
install_gitleaks_binary() {
    if ! command -v curl &> /dev/null && ! command -v wget &> /dev/null; then
        return 1
    fi
    
    # Detect OS and architecture
    OS=""
    ARCH=$(uname -m)
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        OS="linux"
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        OS="darwin"
    else
        return 1
    fi
    
    # Map architecture
    case "$ARCH" in
        x86_64|amd64)
            ARCH="x64"
            ;;
        arm64|aarch64)
            ARCH="arm64"
            ;;
        *)
            return 1
            ;;
    esac
    
    print_info "Attempting to download gitleaks binary for ${OS}_${ARCH}..."
    TEMP_DIR=$(mktemp -d)
    trap "rm -rf $TEMP_DIR" EXIT
    
    # Get latest version
    if command -v curl &> /dev/null; then
        LATEST_VERSION=$(curl -sL https://api.github.com/repos/gitleaks/gitleaks/releases/latest 2>/dev/null | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "")
    elif command -v wget &> /dev/null; then
        LATEST_VERSION=$(wget -qO- https://api.github.com/repos/gitleaks/gitleaks/releases/latest 2>/dev/null | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/' || echo "")
    else
        return 1
    fi
    
    if [ -z "$LATEST_VERSION" ] || [ "$LATEST_VERSION" = "null" ]; then
        trap - EXIT
        rm -rf "$TEMP_DIR"
        return 1
    fi
    
    # Construct download URL
    VERSION_STR="${LATEST_VERSION#v}"
    DOWNLOAD_URL="https://github.com/gitleaks/gitleaks/releases/download/${LATEST_VERSION}/gitleaks_${VERSION_STR}_${OS}_${ARCH}.tar.gz"
    
    # Download
    if command -v curl &> /dev/null; then
        if ! curl -Lf "$DOWNLOAD_URL" -o "$TEMP_DIR/gitleaks.tar.gz" 2>/dev/null; then
            trap - EXIT
            rm -rf "$TEMP_DIR"
            return 1
        fi
    elif command -v wget &> /dev/null; then
        if ! wget -q "$DOWNLOAD_URL" -O "$TEMP_DIR/gitleaks.tar.gz" 2>/dev/null; then
            trap - EXIT
            rm -rf "$TEMP_DIR"
            return 1
        fi
    fi
    
    # Extract
    if ! tar -xzf "$TEMP_DIR/gitleaks.tar.gz" -C "$TEMP_DIR" 2>/dev/null; then
        trap - EXIT
        rm -rf "$TEMP_DIR"
        return 1
    fi
    
    # Find the binary (might be in a subdirectory)
    BINARY_PATH=""
    if [ -f "$TEMP_DIR/gitleaks" ]; then
        BINARY_PATH="$TEMP_DIR/gitleaks"
    elif [ -f "$TEMP_DIR/gitleaks_${VERSION_STR}_${OS}_${ARCH}/gitleaks" ]; then
        BINARY_PATH="$TEMP_DIR/gitleaks_${VERSION_STR}_${OS}_${ARCH}/gitleaks"
    else
        # Try to find it
        BINARY_PATH=$(find "$TEMP_DIR" -name "gitleaks" -type f 2>/dev/null | head -n 1)
    fi
    
    if [ -z "$BINARY_PATH" ] || [ ! -f "$BINARY_PATH" ]; then
        trap - EXIT
        rm -rf "$TEMP_DIR"
        return 1
    fi
    
    # Install to appropriate location
    INSTALL_PATH=""
    if [ "$CI" = true ]; then
        # In CI, install to a location in PATH
        if [ -d "/usr/local/bin" ] && [ -w "/usr/local/bin" ]; then
            mv "$BINARY_PATH" /usr/local/bin/gitleaks 2>/dev/null && chmod +x /usr/local/bin/gitleaks
            INSTALL_PATH="/usr/local/bin"
        elif [ -d "$HOME/.local/bin" ] || mkdir -p "$HOME/.local/bin" 2>/dev/null; then
            mv "$BINARY_PATH" "$HOME/.local/bin/gitleaks" 2>/dev/null && chmod +x "$HOME/.local/bin/gitleaks"
            export PATH="$PATH:$HOME/.local/bin"
            INSTALL_PATH="$HOME/.local/bin"
        else
            # Fallback: install to current directory and add to PATH
            mv "$BINARY_PATH" "./gitleaks" 2>/dev/null && chmod +x "./gitleaks"
            export PATH="$PATH:$(pwd)"
            INSTALL_PATH="$(pwd)"
        fi
    else
        # Local installation
        if sudo -n true 2>/dev/null && sudo mv "$BINARY_PATH" /usr/local/bin/gitleaks 2>/dev/null; then
            sudo chmod +x /usr/local/bin/gitleaks
            INSTALL_PATH="/usr/local/bin"
        elif mkdir -p "$HOME/.local/bin" 2>/dev/null && mv "$BINARY_PATH" "$HOME/.local/bin/gitleaks" 2>/dev/null; then
            chmod +x "$HOME/.local/bin/gitleaks"
            INSTALL_PATH="$HOME/.local/bin"
            print_warning "Installed to ~/.local/bin - make sure it's in your PATH"
        else
            trap - EXIT
            rm -rf "$TEMP_DIR"
            return 1
        fi
    fi
    
    if [ -n "$INSTALL_PATH" ]; then
        trap - EXIT
        rm -rf "$TEMP_DIR"
        print_info "✓ gitleaks installed successfully from binary to $INSTALL_PATH"
        return 0
    fi
    
    trap - EXIT
    rm -rf "$TEMP_DIR"
    return 1
}

# Function to check if gitleaks is installed
check_gitleaks_installed() {
    if command -v gitleaks &> /dev/null; then
        GITLEAKS_VERSION=$(gitleaks version 2>&1 | head -n 1)
        print_info "gitleaks is installed: $GITLEAKS_VERSION"
        return 0
    else
        print_error "gitleaks is not installed"
        echo ""
        
        if [ "$AUTO_INSTALL" = true ]; then
            if install_gitleaks; then
                # Verify installation
                if command -v gitleaks &> /dev/null; then
                    GITLEAKS_VERSION=$(gitleaks version 2>&1 | head -n 1)
                    print_info "gitleaks is now installed: $GITLEAKS_VERSION"
                    return 0
                fi
            fi
            print_error "Auto-installation failed. Please install manually."
            echo ""
        fi
        
        echo "To install gitleaks, you can use one of the following methods:"
        echo ""
        echo "1. Using Homebrew (macOS/Linux):"
        echo "   brew install gitleaks"
        echo ""
        echo "2. Using Go:"
        echo "   go install github.com/gitleaks/gitleaks/v8@latest"
        echo ""
        echo "3. Download binary from:"
        echo "   https://github.com/gitleaks/gitleaks/releases"
        echo ""
        echo "4. Using Docker:"
        echo "   docker pull zricethezav/gitleaks:latest"
        echo ""
        echo "5. Use --install flag to attempt automatic installation:"
        echo "   $0 --install"
        echo ""
        return 1
    fi
}

# Function to display usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Options:
    -p, --path PATH        Path to the repository to scan (default: current directory)
    -v, --verbose          Enable verbose output
    --no-git               Scan files directly without git history
    -r, --report PATH      Save report to file (JSON format)
    --install              Attempt to automatically install gitleaks if not found
    -h, --help             Show this help message

Examples:
    $0                          # Scan current directory
    $0 --install                # Auto-install gitleaks if missing, then scan
    $0 -p /path/to/repo        # Scan specific repository
    $0 -v --report report.json  # Verbose scan with JSON report
    $0 --no-git                # Scan files without git history

EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -p|--path)
            REPO_PATH="$2"
            shift 2
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        --no-git)
            NO_GIT=true
            shift
            ;;
        -r|--report)
            REPORT_PATH="$2"
            shift 2
            ;;
        --install)
            AUTO_INSTALL=true
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Main execution
main() {
    echo "=========================================="
    echo "  Gitleaks Security Scan"
    echo "=========================================="
    echo ""

    # Check if gitleaks is installed
    if ! check_gitleaks_installed; then
        exit 1
    fi

    # Check if repository path exists
    if [ ! -d "$REPO_PATH" ]; then
        print_error "Repository path does not exist: $REPO_PATH"
        exit 1
    fi

    print_info "Scanning repository: $REPO_PATH"
    echo ""

    # Build gitleaks command
    GITLEAKS_CMD="gitleaks detect"

    if [ "$NO_GIT" = true ]; then
        GITLEAKS_CMD="$GITLEAKS_CMD --no-git"
    fi

    if [ "$VERBOSE" = true ]; then
        GITLEAKS_CMD="$GITLEAKS_CMD --verbose"
    fi

    # In CI, always generate a report
    if [ "$CI" = true ] && [ -z "$REPORT_PATH" ]; then
        REPORT_PATH="gitleaks-report.json"
        mkdir -p "$(dirname "$REPORT_PATH")" 2>/dev/null || true
    fi

    if [ -n "$REPORT_PATH" ]; then
        GITLEAKS_CMD="$GITLEAKS_CMD --report-path $REPORT_PATH"
        print_info "Report will be saved to: $REPORT_PATH"
    fi

    # Add source path
    GITLEAKS_CMD="$GITLEAKS_CMD --source $REPO_PATH"
    
    # In CI, add exit code option for better error handling
    if [ "$CI" = true ]; then
        GITLEAKS_CMD="$GITLEAKS_CMD --exit-code 1"
    fi

    # Run gitleaks
    print_info "Running gitleaks scan..."
    if [ "$CI" = true ]; then
        print_info "Running in CI/CD mode"
    fi
    echo ""

    # Capture output for CI
    if [ "$CI" = true ]; then
        set +e  # Don't exit on error in CI, we'll handle it
        eval $GITLEAKS_CMD 2>&1 | tee gitleaks-output.log
        EXIT_CODE=${PIPESTATUS[0]}
        set -e
    else
        if eval $GITLEAKS_CMD; then
            EXIT_CODE=0
        else
            EXIT_CODE=$?
        fi
    fi

    echo ""
    if [ $EXIT_CODE -eq 0 ]; then
        print_info "✓ Scan completed successfully - No secrets detected!"
    elif [ $EXIT_CODE -eq 1 ]; then
        print_error "✗ Secrets detected in the repository!"
        echo ""
        if [ "$CI" = true ]; then
            print_error "This check failed because secrets were detected."
            print_error "Please review the findings and remove any exposed secrets."
            if [ -f "gitleaks-output.log" ]; then
                echo ""
                print_info "Full scan output:"
                cat gitleaks-output.log
            fi
        else
            print_warning "Please review the findings above and remove any exposed secrets."
            print_warning "If secrets were committed, consider rotating them immediately."
        fi
    else
        print_error "✗ Scan failed with exit code: $EXIT_CODE"
    fi

    echo ""
    echo "=========================================="
    
    # In CI, ensure report exists even on success
    if [ "$CI" = true ] && [ -n "$REPORT_PATH" ] && [ ! -f "$REPORT_PATH" ] && [ $EXIT_CODE -eq 0 ]; then
        echo "{}" > "$REPORT_PATH"  # Create empty report for successful scans
    fi
    
    exit $EXIT_CODE
}

# Run main function
main


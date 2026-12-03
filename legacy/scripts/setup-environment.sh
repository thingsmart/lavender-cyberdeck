#!/bin/bash
# Setup Build Environment for LineageOS + Kali NetHunter
# Redmi Note 7 (lavender) Development Environment
# Author: NetHunter Build Team
# Date: 2025-10-17

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
BUILD_DIR="${HOME}/nethunter-build"
MIN_DISK_SPACE_GB=250
MIN_RAM_GB=14

# Helper functions
print_header() {
    echo -e "${BLUE}================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================================${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

check_root() {
    if [ "$EUID" -eq 0 ]; then
        print_error "Please do not run this script as root"
        exit 1
    fi
}

check_disk_space() {
    print_header "Checking Disk Space"

    available_space=$(df -BG "${HOME}" | awk 'NR==2 {print $4}' | sed 's/G//')

    echo "Available space: ${available_space}GB"
    echo "Required space: ${MIN_DISK_SPACE_GB}GB"

    if [ "$available_space" -lt "$MIN_DISK_SPACE_GB" ]; then
        print_error "Insufficient disk space!"
        print_warning "You need at least ${MIN_DISK_SPACE_GB}GB available"
        print_warning "Current available: ${available_space}GB"
        echo
        read -p "Do you want to continue anyway? (y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    else
        print_success "Disk space check passed"
    fi
}

check_ram() {
    print_header "Checking RAM"

    total_ram=$(free -g | awk '/^Mem:/{print $2}')

    echo "Total RAM: ${total_ram}GB"
    echo "Recommended RAM: ${MIN_RAM_GB}GB+"

    if [ "$total_ram" -lt "$MIN_RAM_GB" ]; then
        print_warning "Low RAM detected (${total_ram}GB)"
        print_warning "Build process may be slow. Consider:"
        print_warning "  - Closing other applications"
        print_warning "  - Reducing parallel jobs (-j flag)"
        print_warning "  - Using swap space"
    else
        print_success "RAM check passed"
    fi
}

check_os() {
    print_header "Checking Operating System"

    if [ -f /etc/os-release ]; then
        . /etc/os-release
        echo "OS: $NAME $VERSION"

        case "$ID" in
            ubuntu)
                if [[ "$VERSION_ID" < "20.04" ]]; then
                    print_warning "Ubuntu version < 20.04 detected"
                    print_warning "Some packages may not be available"
                else
                    print_success "Ubuntu $VERSION_ID detected"
                fi
                ;;
            debian)
                print_success "Debian $VERSION_ID detected"
                ;;
            arch|manjaro)
                print_warning "Arch-based system detected"
                print_warning "You may need to adapt package names"
                ;;
            *)
                print_warning "Unsupported OS detected: $ID"
                print_warning "Proceed with caution"
                ;;
        esac
    else
        print_error "Cannot detect OS version"
        exit 1
    fi
}

install_dependencies() {
    print_header "Installing Build Dependencies"

    echo "This will install ~2GB of packages"
    read -p "Continue? (Y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Nn]$ ]]; then
        print_warning "Skipping dependency installation"
        return
    fi

    print_warning "This requires sudo privileges"

    # Update package lists
    echo "Updating package lists..."
    sudo apt update

    # Install packages
    echo "Installing build essentials..."
    sudo apt install -y \
        bc bison build-essential ccache curl flex \
        g++-multilib gcc-multilib git git-lfs gnupg gperf \
        imagemagick lib32ncurses5-dev lib32readline-dev \
        lib32z1-dev libelf-dev liblz4-tool libncurses5 \
        libncurses5-dev libsdl1.2-dev libssl-dev libxml2 \
        libxml2-utils lzop pngcrush rsync schedtool \
        squashfs-tools xsltproc zip zlib1g-dev \
        python-is-python3 python3 python3-pip python3-venv \
        openjdk-11-jdk \
        || print_error "Some packages failed to install"

    echo "Installing cross-compilation tools..."
    sudo apt install -y \
        gcc-aarch64-linux-gnu gcc-arm-linux-gnueabi \
        clang llvm lld \
        || print_error "Some toolchain packages failed"

    echo "Installing additional tools..."
    sudo apt install -y \
        android-sdk-platform-tools adb fastboot \
        repo \
        || print_warning "Some optional tools failed to install"

    print_success "Dependencies installation completed"
}

setup_repo_tool() {
    print_header "Setting up repo tool"

    if command -v repo &> /dev/null; then
        print_success "repo tool already installed"
        repo version
        return
    fi

    echo "Installing repo tool..."
    mkdir -p ~/bin

    if [ ! -f ~/bin/repo ]; then
        curl https://storage.googleapis.com/git-repo-downloads/repo > ~/bin/repo
        chmod a+x ~/bin/repo
        print_success "repo tool installed to ~/bin/repo"
    fi

    # Check if ~/bin is in PATH
    if [[ ":$PATH:" != *":$HOME/bin:"* ]]; then
        echo 'export PATH=~/bin:$PATH' >> ~/.bashrc
        print_warning "Added ~/bin to PATH in ~/.bashrc"
        print_warning "Run 'source ~/.bashrc' or restart terminal"
    fi
}

setup_ccache() {
    print_header "Setting up ccache"

    if ! command -v ccache &> /dev/null; then
        print_error "ccache not installed"
        return 1
    fi

    # Set ccache size
    ccache -M 50G
    print_success "ccache size set to 50GB"

    # Add to bashrc if not already there
    if ! grep -q "USE_CCACHE" ~/.bashrc; then
        cat >> ~/.bashrc << 'EOF'

# ccache configuration for Android builds
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
export CCACHE_DIR=~/.ccache
EOF
        print_success "ccache configuration added to ~/.bashrc"
    else
        print_success "ccache already configured in ~/.bashrc"
    fi

    # Show ccache stats
    echo
    echo "ccache statistics:"
    ccache -s
}

configure_git() {
    print_header "Configuring Git"

    git_name=$(git config --global user.name || echo "")
    git_email=$(git config --global user.email || echo "")

    if [ -z "$git_name" ]; then
        echo "Git user.name not configured"
        read -p "Enter your name: " name
        git config --global user.name "$name"
        print_success "Git user.name set to: $name"
    else
        print_success "Git user.name: $git_name"
    fi

    if [ -z "$git_email" ]; then
        echo "Git user.email not configured"
        read -p "Enter your email: " email
        git config --global user.email "$email"
        print_success "Git user.email set to: $email"
    else
        print_success "Git user.email: $git_email"
    fi
}

create_directory_structure() {
    print_header "Creating Directory Structure"

    echo "Build directory will be created at: $BUILD_DIR"
    read -p "Continue? (Y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Nn]$ ]]; then
        print_warning "Skipping directory creation"
        return
    fi

    mkdir -p "${BUILD_DIR}"/{lineageos,kernels,nethunter,toolchains,drivers,out,scripts}
    mkdir -p "${BUILD_DIR}/out"/{kernel,rom,nethunter}

    print_success "Directory structure created at: $BUILD_DIR"

    # Create README in each directory
    cat > "${BUILD_DIR}/README.md" << 'EOF'
# NetHunter Build Environment for Redmi Note 7

## Directory Structure

- `lineageos/` - LineageOS source tree
- `kernels/` - Kernel sources and build scripts
- `nethunter/` - NetHunter components
- `toolchains/` - Cross-compilation toolchains
- `drivers/` - External WiFi/BT drivers
- `out/` - Build outputs
- `scripts/` - Build automation scripts

## Getting Started

1. Run sync scripts to download sources
2. Configure kernel for NetHunter
3. Build kernel
4. Build ROM
5. Create flashable packages

See DEVELOPMENT_PLAN.md for detailed instructions.
EOF

    print_success "Created README.md"
}

install_python_packages() {
    print_header "Installing Python Packages"

    echo "Installing required Python packages..."
    pip3 install --user \
        GitPython \
        requests \
        colorama \
        || print_warning "Some Python packages failed to install"

    print_success "Python packages installed"
}

check_device_connection() {
    print_header "Checking Device Connection (Optional)"

    if ! command -v adb &> /dev/null; then
        print_warning "adb not found, skipping device check"
        return
    fi

    echo "Checking for connected Android devices..."
    adb devices -l

    device_count=$(adb devices | grep -c "device$" || true)

    if [ "$device_count" -gt 0 ]; then
        print_success "$device_count device(s) connected"
    else
        print_warning "No devices connected (this is OK for now)"
    fi
}

show_next_steps() {
    print_header "Setup Complete!"

    echo
    echo "Next steps:"
    echo
    echo "1. Source your environment:"
    echo "   ${YELLOW}source ~/.bashrc${NC}"
    echo
    echo "2. Review the development plan:"
    echo "   ${YELLOW}less DEVELOPMENT_PLAN.md${NC}"
    echo
    echo "3. Choose your target LineageOS version:"
    echo "   - LineageOS 20 (Android 13) - Stable"
    echo "   - LineageOS 22.2 (Android 15) - Latest"
    echo
    echo "4. Run source sync script (will be created):"
    echo "   ${YELLOW}./scripts/sync-sources.sh --lineageos-20${NC}"
    echo "   or"
    echo "   ${YELLOW}./scripts/sync-sources.sh --lineageos-22${NC}"
    echo
    echo "5. Configure and build kernel:"
    echo "   ${YELLOW}./scripts/build-kernel.sh${NC}"
    echo
    echo "Build directory: ${YELLOW}${BUILD_DIR}${NC}"
    echo
    print_success "Environment setup complete!"
}

# Main execution
main() {
    print_header "NetHunter Build Environment Setup"
    echo "This script will prepare your system for building LineageOS + NetHunter"
    echo

    check_root
    check_os
    check_disk_space
    check_ram

    echo
    read -p "Continue with setup? (Y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Nn]$ ]]; then
        echo "Setup cancelled"
        exit 0
    fi

    install_dependencies
    setup_repo_tool
    setup_ccache
    configure_git
    install_python_packages
    create_directory_structure
    check_device_connection

    show_next_steps
}

# Run main function
main "$@"
